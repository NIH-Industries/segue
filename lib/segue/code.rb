# frozen_string_literal: true

require "io/console"
require "rqrcode_core"
require "uri"

module Segue
  # The code that segue setup shows, for a phone's camera to read. It's a link
  # that opens the app, holding the key that can play the music and no more:
  #
  #   segue://source?kind=backblaze&id=<key ID>&key=<application key>
  class Code
    # Wide enough that a camera can tell where it stops.
    MARGIN = 4
    # Black and white whatever the terminal's own colours, as cameras want it.
    DARK = 16
    LIGHT = 231

    attr_reader :link

    def initialize(key)
      @link = "segue://source?#{{ kind: "backblaze", id: key.id, key: key.secret }.map do |name, value|
        "#{name}=#{URI.encode_uri_component(value)}"
      end.join("&")}"
    end

    # Each character is two squares, one above the other, which makes them square.
    def lines
      rows = squares
      rows << Array.new(rows.first.length, false) if rows.length.odd?
      rows.each_slice(2).map do |top, bottom|
        "#{top.zip(bottom).map { |upper, lower| "\e[38;5;#{colour(upper)};48;5;#{colour(lower)}m▀" }.join}\e[0m"
      end
    end

    # Whether there's room for it, on something that a camera could see.
    def fits?(out)
      return false unless out.respond_to?(:winsize) && out.tty?

      rows, columns = out.winsize
      columns >= squares.first.length && rows >= lines.length
    end

    def squares
      code = RQRCodeCore::QRCode.new(link, level: :l).modules
      blank = Array.new(code.length + (MARGIN * 2), false)
      side = Array.new(MARGIN, false)
      Array.new(MARGIN) { blank.dup } + code.map { |row| side + row + side } + Array.new(MARGIN) { blank.dup }
    end

    private

    def colour(dark)
      dark ? DARK : LIGHT
    end
  end
end
