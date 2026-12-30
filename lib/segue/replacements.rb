# frozen_string_literal: true

require "etc"
require "open3"
require_relative "analysis"
require_relative "bucket"
require_relative "pool"
require_relative "queue"

module Segue
  # Tracks that have changed since they were uploaded, whose copies in the
  # bucket a sync would replace. If a drive is failing, or an edit went wrong,
  # those may be the only good ones left, so each is listened to first.
  class Replacements
    class Failure < StandardError; end

    PROGRESS = 100
    # How rclone says there's no such directory, as before the first sync.
    NOTHING_THERE = 3

    def initialize(root, remote, out: $stdout)
      @root = root
      @remote = remote
      @out = out
    end

    # What is wrong with each that seems damaged, of the files about to be copied.
    def damaged(copies)
      tracks = copies.select { |name| Segue::Queue::EXTENSIONS.include?(File.extname(name).downcase) }
      changed = tracks.empty? ? [] : tracks & there
      return {} if changed.empty?

      @out.puts "checking #{changed.length} changed tracks before they replace the copies in #{@remote}"
      check(changed).compact.sort.to_h
    end

    private

    def check(names)
      found = {}
      Segue::Pool.each(names, workers: Etc.nprocessors, work: method(:listen)) do |name, damage|
        found[name] = damage.is_a?(StandardError) ? damage.message : damage
        @out.puts "#{found.length}/#{names.length} checked" if (found.length % PROGRESS).zero?
      end
      found
    end

    def listen(name)
      Segue::Analysis.listen(File.join(@root, name))[:damage]
    end

    def there
      listed, problem, status = Open3.capture3(Segue::Bucket.environment, "rclone", "lsf", "--recursive",
                                               "--files-only", "--fast-list", @remote)
      return [] if status.exitstatus == NOTHING_THERE
      raise Failure, "rclone couldn't list #{@remote}: #{problem.lines.last}" unless status.success?

      listed.force_encoding(Encoding::UTF_8).lines(chomp: true)
    end
  end
end
