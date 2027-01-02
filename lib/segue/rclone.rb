# frozen_string_literal: true

require "open3"
require_relative "bucket"

module Segue
  # Reading from somewhere that rclone knows, which is never written to.
  module Rclone
    class Failure < StandardError; end

    # It would otherwise go on trying for minutes when there's no internet, and
    # whoever is asking has its own idea of when to try again.
    OPTIONS = ["--retries", "1", "--low-level-retries", "3", "--contimeout", "10s", "--timeout", "30s"].freeze
    # What it exits with for a directory or a file that isn't there.
    NOT_FOUND = [3, 4].freeze

    module_function

    def join(remote, key)
      remote.end_with?("/", ":") ? "#{remote}#{key}" : "#{remote}/#{key}"
    end

    # Whether the file was there to copy. Some places have no directories, and
    # there rclone takes a file that's missing for an empty one and is happy to
    # have copied nothing, so what matters is whether anything arrived.
    def copy(from, to)
      _, log, status = run("copyto", from, to)
      return File.file?(to) if status.success?
      return false if NOT_FOUND.include?(status.exitstatus)

      raise Failure, reason(log)
    end

    # Whether there's anything there at all.
    def anything?(remote)
      list, log, status = run("lsf", remote)
      return !list.strip.empty? if status.success?

      raise Failure, reason(log)
    end

    def run(*)
      Open3.capture3(Segue::Bucket.environment, "rclone", *, *OPTIONS)
    rescue Errno::ENOENT
      raise Failure, "it needs rclone, which isn't installed"
    end

    def reason(log)
      log.lines.last.to_s.strip
    end
  end
end
