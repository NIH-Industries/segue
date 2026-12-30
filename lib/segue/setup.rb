# frozen_string_literal: true

require_relative "analyser"
require_relative "backblaze"
require_relative "bucket"
require_relative "bucket_maker"
require_relative "covers"
require_relative "library"
require_relative "preferences"
require_relative "prompt"
require_relative "publisher"
require_relative "quality_command"
require_relative "scanner"
require_relative "syncer"

module Segue
  # segue setup: gets a collection from a folder to the app, asking for what it
  # needs. What can be played comes first, and the slow listening last.
  #
  # Everything it's told is remembered and every step carries on from where it
  # got to, so it's also what to run after being stopped, or with more music.
  class Setup
    class Failure < StandardError; end

    FAILURES = [Failure, Segue::Backblaze::Failure, Segue::BucketMaker::Failure, Segue::Prompt::Closed, Segue::Publisher::Failure,
                Segue::Syncer::Failure, Segue::Replacements::Failure].freeze

    def self.command
      new.run
    rescue Interrupt
      puts "\nstopped - run segue setup again to carry on"
    rescue *FAILURES => e
      abort e.message
    end

    def initialize(library = Segue::Library.new, input: $stdin, out: $stdout, backblaze: Segue::Backblaze.method(:new))
      @library = library
      @input = input
      @out = out
      @prompt = Segue::Prompt.new(input: input, out: out)
      @backblaze = backblaze
      @preferences = Segue::Preferences.new
    end

    def run
      root = collection
      remote = destination
      scan(root)
      return unless agreed?(root, remote) && send_music(remote)

      explain_app
      listen(remote)
      say "", "When you get more music, put it in the folder and run segue setup again."
    end

    private

    def say(*lines)
      @prompt.say(*lines)
    end

    # Where the music is, which only has to be asked once.
    def collection
      known = @library.root
      return known if known && @preferences[:setup] == known && File.directory?(known)

      loop do
        root = folder(@prompt.ask("Which folder is your music in?", known))
        if !File.directory?(root)
          say "There's no folder at #{root}. If it's on a drive, is it connected?"
        elsif [Dir.home, "/"].include?(root)
          say "Everything in the folder is uploaded, so it has to be one with only music in it."
        else
          return replacing?(root) ? root : raise(Failure, "nothing was changed")
        end
      end
    end

    # As typed, or as a terminal puts it when a folder is dragged there.
    def folder(answer)
      path = File.expand_path(answer)
      File.directory?(path) ? path : File.expand_path(answer.gsub(/\A(['"])(.*)\1\z/, '\2').gsub(/\\(.)/, '\1'))
    end

    # The library is of one folder, and scanning another forgets the first.
    def replacing?(root)
      count = @library.count
      return true if count.zero? || [nil, root].include?(@library.root)

      say "segue already knows #{count} tracks in #{@library.root}.",
          "It keeps one collection, so it would forget those, and any cues you've set."
      @prompt.agree?("Change to #{root}?", default: false)
    end

    # Wherever it already goes, or a bucket made for it.
    def destination
      known = @preferences[:publish]
      return known if known

      (Segue::Bucket.load || Segue::BucketMaker.new(@prompt, @backblaze).make).remote.tap { |remote| @preferences[:publish] = remote }
    end

    def scan(root)
      say "", "Reading what's in #{root}"
      Segue::Scanner.new(@library, out: @out).scan(root)
      count = @library.count
      raise Failure, "there's no music in #{root}" if count.zero?
    end

    # All that will go, music or not, before any of it does.
    def agreed?(root, remote)
      return true if @preferences[:setup] == root

      paths = Dir.glob("**/*", File::FNM_DOTMATCH, base: root).map { |name| File.join(root, name) }
      files = paths.select { |path| File.file?(path) }
      others = files.length - @library.count
      say "", "#{@library.count} tracks#{", and #{others} other files" if others.positive?}: " \
              "#{size(files)} to keep in #{remote}."
      agreed = @prompt.agree?("Upload everything in #{root}?", default: true)
      agreed ? @preferences[:setup] = root : say("nothing was uploaded")
      agreed
    end

    def size(files)
      megabytes = files.sum { |path| File.size(path) } / 1e6
      megabytes < 1000 ? "#{megabytes.ceil} MB" : "#{(megabytes / 1000).round(1)} GB"
    end

    def send_music(remote)
      say "", "Uploading. If it's stopped, run segue setup again and it carries on."
      sent = Segue::Syncer.new(@library, out: @out, input: @input).sync(remote)
      Segue::Publisher.new(@library, out: @out).publish(remote) if sent
      sent
    end

    def explain_app
      bucket = Segue::Bucket.load
      return unless bucket && @preferences[:publish] == bucket.remote

      say "", "Your music is ready to play. In the app's settings, change the source to Backblaze B2 and enter:", ""
      unless bucket.playing
        return say("  a read-only key for #{bucket.name}, which you can make on #{Segue::BucketMaker::KEYS}")
      end

      say "  Key ID           #{bucket.playing.id}", "  Application key  #{bucket.playing.secret}", "",
          "It can play your music but not change it. Keep it to yourself, as anyone with it could listen too."
    end

    # Whatever it's heard is sent, even if it was stopped part way.
    def listen(remote)
      due = (@library.unanalysed(Segue::Analyser::VERSION) + @library.unmeasured).uniq { |track| track[:key] }.length
      if due.positive?
        say "", "It can sound better. Once segue has listened to a track, the app knows where it really ends,",
            "and how loud it is. There are #{due} to listen to, which can take hours.",
            "You can play music meanwhile, and stop this with ctrl-c."
        return unless @prompt.agree?("Start now?", default: true)
      end
      hear
      Segue::Publisher.new(@library, out: @out).publish(remote)
    end

    def hear
      [Segue::Covers, Segue::Analyser, Segue::QualityCommand].each { |step| step.new(@library, out: @out).run }
    rescue Interrupt
      say "", "Stopped. Sending what it's found so far. Run segue setup again to carry on."
    end
  end
end
