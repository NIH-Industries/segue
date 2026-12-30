# frozen_string_literal: true

require "etc"
require "stringio"
require_relative "analyser"
require_relative "covers"
require_relative "quality_command"

module Segue
  # The slow part of segue setup: everything that takes listening to a track.
  # A few are done first, which is all there is to do for a few albums, and says
  # how long the rest should take on this computer and this drive.
  class Listening
    # Enough to keep every core busy for a moment.
    SAMPLE = Etc.nprocessors * 2

    def initialize(library, prompt, out: $stdout, sample: SAMPLE)
      @library = library
      @prompt = prompt
      @out = out
      @sample = sample
    end

    # Whatever it's heard is worth sending, even if it was stopped part way.
    def run
      due = self.due
      rest = due.length > @sample ? due - try(due) : due
      return if rest.length > @sample && !agreed?(rest)

      [Segue::Covers, Segue::Analyser, Segue::QualityCommand].each { |step| step.new(@library, out: @out).run }
    rescue Interrupt
      @prompt.say "", "Stopped. Sending what it's found so far. Run segue setup again to carry on."
    end

    def self.roughly(seconds)
      minutes = (seconds / 60.0).ceil
      return "a minute or so" if minutes < 2
      return "about #{minutes} minutes" if minutes <= 10
      return "about #{(minutes / 5.0).ceil * 5} minutes" if minutes <= 90

      "about #{(minutes / 60.0).round} hours"
    end

    private

    def due
      (@library.unanalysed(Segue::Analyser::VERSION) + @library.unmeasured).uniq { |track| track[:key] }
    end

    # Spread through the collection, as one album can be unlike the rest.
    def try(due)
      tracks = due.sample(@sample)
      @prompt.say "", "Listening to #{tracks.length} tracks, to see how long the rest would take"
      heard = StringIO.new
      started = now
      Segue::Analyser.new(@library, out: heard).run(tracks)
      Segue::QualityCommand.new(@library, out: StringIO.new).run(tracks)
      @pace = (now - started) / length(tracks)
      @out.puts heard.string if heard.string.include?("damaged")
      tracks
    end

    def agreed?(rest)
      @prompt.say "", "It can sound better. Once segue has listened to a track, the app knows where it really ends,",
                  "and how loud it is. There are #{rest.length} more to listen to, which should take " \
                  "#{self.class.roughly(@pace * length(rest))}.",
                  "You can play music meanwhile, and stop this with ctrl-c."
      @prompt.agree?("Start now?", default: true)
    end

    # How long they'd take to play, which is what the work goes by.
    def length(tracks)
      [tracks.sum { |track| track[:length].to_i }, 1].max
    end

    def now
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
