# frozen_string_literal: true

module Segue
  # The shape of a whole track, how loud it is from one end to the other, kept
  # small: a byte for each of a few hundred slices. Worked out from the same
  # level curve as the cue points, so it costs no listening of its own.
  #
  # Each byte is a level in decibels, from 0 for FLOOR_DB or quieter to 255
  # for full scale, and seconds is how long the track they cover really is.
  Waveform = Struct.new(:seconds, :shape) do
    def self.from(levels)
      return if levels.empty?

      shape = Array.new(self::SLICES) do |index|
        from, to = [index, index + 1].map { |edge| edge * levels.length / self::SLICES }
        byte(levels[from...[to, from + 1].max].map(&:last))
      end
      new(levels.last.first + Segue::Analysis::WINDOW, shape)
    end

    # The mean of the power rather than of the decibels, which one silent
    # window would drag all the way down.
    def self.byte(levels)
      power = levels.sum { |level| 10**(level / 10.0) } / levels.length
      return 0 unless power.positive?

      (255 * (1 - (10 * Math.log10(power) / self::FLOOR_DB))).round.clamp(0, 255)
    end

    # How tall to draw each of so many columns, from 0.0 to 1.0 for the
    # loudest of them. Loudness falls away too slowly in decibels to look like
    # much, so this is amplitude.
    def heights(columns)
      amplitudes = self.amplitudes
      heights = Array.new(columns) do |index|
        from, to = [index, index + 1].map { |edge| edge * amplitudes.length / columns }
        slice = amplitudes[from...[to, from + 1].max]
        slice.sum / slice.length
      end
      tallest = heights.max.to_f
      tallest.positive? ? heights.map { |height| height / tallest } : heights
    end

    def amplitudes
      shape.map { |byte| byte.zero? ? 0.0 : 10**(self.class::FLOOR_DB * (1 - (byte / 255.0)) / 20) }
    end
  end

  Waveform::SLICES = 400
  Waveform::FLOOR_DB = -60.0
end
