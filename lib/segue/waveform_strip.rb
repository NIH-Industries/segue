# frozen_string_literal: true

require_relative "cues"
require_relative "waveform"

module Segue
  # The playing track's waveform across the screen, two rows tall: what has
  # been played in one colour, what is to come in another, and whatever the
  # cue points leave out faint.
  module WaveformStrip
    BLOCKS = [" ", *"▁".."█"].freeze
    ROWS = 2
    PLAYED = 2
    TO_COME = 7
    LEFT_OUT = 8
    PLAYHEAD = 11

    module_function

    def lines(state, width)
      waveform = state[:waveform]
      return [] unless state[:track] && waveform && width.positive?

      waveform = Segue::Waveform.new(waveform[:seconds], waveform[:shape])
      colours = colours(state, waveform.seconds, width)
      heights = waveform.heights(width).map { |height| eighths(height) }
      (ROWS - 1).downto(0).flat_map { |row| row(heights, colours, row) + [[0, "\n"]] } + [[0, "\n"]]
    end

    # Any sound at all shows, so only silence looks empty.
    def eighths(height)
      height.positive? ? (height * ROWS * 8).ceil : 0
    end

    def row(heights, colours, row)
      blocks = heights.map { |height| BLOCKS[(height - (row * 8)).clamp(0, 8)] }
      runs = colours.zip(blocks).chunk_while { |one, other| one.first == other.first }
      runs.map { |run| [run.first.first, run.map(&:last).join] }
    end

    def colours(state, seconds, width)
      cues = Segue::Cues.new(seconds, state[:marks])
      position = state[:position].to_f
      head = (position * width / seconds).floor.clamp(0, width - 1)
      Array.new(width) do |column|
        next PLAYHEAD if column == head

        time = (column + 0.5) * seconds / width
        next LEFT_OUT if time < cues.start || time > cues.finish || cues.resume_from(time)

        column < head ? PLAYED : TO_COME
      end
    end
  end
end
