# frozen_string_literal: true

require_relative "duration"

module Segue
  # What ffmpeg had to say about a file as it decoded it, for a sign that it's
  # damaged. A file can be cut short without a word of complaint, so how much
  # there was is held against how much the file says it has.
  #
  # Only ever a reason to ask: old files can have an oddity or two that was
  # always there and can't be heard.
  module Damage
    module_function

    ERROR = /\[(?:error|fatal|panic)\] /
    # Without a proper header the length is only worked out from the bitrate.
    GUESSED = "Estimating duration from bitrate"
    # Files round their lengths, and encoders pad them.
    SHORT = 0.97
    SLACK = 1.0

    def found(log, heard)
      return "can't be read" if heard.zero?

      said = length(log)
      if said && !log.include?(GUESSED) && heard < (said * SHORT) - SLACK
        "stops at #{Segue::Duration.clock(heard.to_i)} of #{Segue::Duration.clock(said.to_i)}"
      elsif log.match?(ERROR)
        "has parts that can't be read"
      end
    end

    def length(log)
      log[/Duration: (\d+:\d+:[\d.]+)/, 1]&.split(":")&.reduce(0) { |total, part| (total * 60) + part.to_f }
    end
  end
end
