# frozen_string_literal: true

require_relative "preferences"
require_relative "rclone"
require_relative "source"

module Segue
  # segue remote: where the collection is kept, for a library that is somewhere
  # other than this machine. Tracks queued from a file rather than found in the
  # library are unaffected - they are always played from where they sit.
  #
  #   segue remote b2:my-music             a bucket that rclone knows
  #   segue remote http://localhost:8080   anything serving the same files
  #   segue remote off                     back to local files
  #   segue remote                         which it is
  module RemoteCommand
    OFF = %w[off none local].freeze

    module_function

    def call(value)
      preferences = Segue::Preferences.new
      if value
        value = nil if OFF.include?(value.downcase)
        check(value) if Segue::Source.rclone?(value)
        preferences[:remote] = value
      end
      base = preferences[:remote]
      puts base ? "playing the library from #{base}" : "playing the library from local files"
    end

    # Finding out now beats finding out from silence.
    def check(remote)
      abort "there's nothing in #{remote}" unless Segue::Rclone.anything?(remote)
    rescue Segue::Rclone::Failure => e
      abort "can't play from #{remote}: #{e.message}"
    end
  end
end
