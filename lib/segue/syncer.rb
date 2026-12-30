# frozen_string_literal: true

require "json"
require "open3"
require_relative "bucket"
require_relative "library"
require_relative "preferences"
require_relative "replacements"

module Segue
  # Makes a bucket match the collection, deletions and all - so the danger is
  # a collection that isn't really there, which would look like one with
  # everything deleted. A drive that has gone leaves no directory, or an empty
  # one where it was mounted, and either stops this before it starts.
  #
  # What would be deleted is worked out first and has to be agreed to, and no
  # more than that can go even if the drive disappears part way through. A
  # damaged track doesn't replace a good one without being agreed to either.
  class Syncer
    class Failure < StandardError; end

    SAMPLE = 200
    # How much of the sample has to be there. Not all of it, since clearing
    # things out is what a sync is for.
    PRESENT = 0.8
    SHOWN = 20
    OPTIONS = ["--fast-list", "--transfers", "8", "--exclude", ".DS_Store", "--exclude", ".Spotlight-V100/**",
               "--exclude", ".fseventsd/**", "--exclude", ".Trashes/**", "--exclude", "._*"].freeze

    # Shares where it goes with publish, which puts the library in the same place.
    def self.command(remote)
      preferences = Segue::Preferences.new
      preferences[:publish] = remote if remote
      new.sync(preferences[:publish])
    rescue Failure, Replacements::Failure => e
      abort e.message
    end

    def initialize(library = Segue::Library.new, out: $stdout, input: $stdin)
      @library = library
      @out = out
      @input = input
    end

    # Gives back where it went, unless what it would delete wasn't agreed to.
    def sync(remote)
      raise Failure, "say where to: segue sync b2:my-music" unless remote

      root = check(@library.root)
      copies, deletions = plan(root, remote)
      unless agreed?(deletions)
        @out.puts "nothing was changed"
        return
      end

      kept = kept(Segue::Replacements.new(root, remote, out: @out).damaged(copies))
      done = system(Segue::Bucket.environment, "rclone", "sync", root, remote, *OPTIONS, *kept,
                    "--max-delete", deletions.length.to_s, "--progress")
      raise Failure, "rclone didn't finish - run it again to carry on" unless done

      @out.puts "#{remote} matches #{root}#{", but for the damaged tracks" if kept.any?}"
      remote
    end

    private

    def check(root)
      raise Failure, "the collection isn't at #{root || "any known place"} - is the drive connected?" unless
        root && File.directory?(root)

      sample = @library.tracks.sample(SAMPLE)
      raise Failure, "nothing has been scanned, so there's no telling if the drive is really there" if sample.empty?

      there = sample.count { |track| File.file?(track[:path]) }
      return root if there >= sample.length * PRESENT

      raise Failure, "only #{there} of #{sample.length} tracks looked for are at #{root}, so nothing was synced - " \
                     "if you meant to clear out that much, run segue scan first"
    end

    # What would be copied, and what would be deleted.
    def plan(root, remote)
      _, log, status = Open3.capture3(Segue::Bucket.environment, "rclone", "sync", root, remote, *OPTIONS,
                                      "--dry-run", "--use-json-log")
      raise Failure, "rclone couldn't compare them: #{log.lines.last}" unless status.success?

      skipped = skipped(log)
      %w[copy delete].map { |action| skipped.filter_map { |what, object| object if what == action } }
    rescue Errno::ENOENT
      raise Failure, "syncing needs rclone"
    end

    # What rclone would have done, and to what.
    def skipped(log)
      log.lines.filter_map do |line|
        JSON.parse(line).values_at("skipped", "object")
      rescue JSON::ParserError
        nil
      end
    end

    # Has rclone leave the bucket's copies of damaged tracks alone, unless told not to.
    def kept(damaged)
      return [] if damaged.empty?

      @out.puts "changed since they were uploaded, and may be damaged:"
      damaged.first(SHOWN).each { |name, damage| @out.puts "  #{name} (#{damage})" }
      @out.puts "  and #{damaged.length - SHOWN} more" if damaged.length > SHOWN
      @out.print "replace the copies in the bucket with these? [y/N] "
      return [] if @input.gets.to_s.strip.casecmp?("y")

      @out.puts "keeping the copies in the bucket"
      damaged.keys.flat_map { |name| ["--exclude", "/#{name.gsub(/[\\*?\[\]{}]/) { |special| "\\#{special}" }}"] }
    end

    def agreed?(deletions)
      return true if deletions.empty?

      @out.puts "no longer on the drive, and to be deleted from the bucket for good:"
      deletions.sort.first(SHOWN).each { |name| @out.puts "  #{name}" }
      @out.puts "  and #{deletions.length - SHOWN} more" if deletions.length > SHOWN
      @out.print "delete #{deletions.length} files? [y/N] "
      @input.gets.to_s.strip.casecmp?("y")
    end
  end
end
