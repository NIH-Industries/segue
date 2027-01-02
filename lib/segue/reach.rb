# frozen_string_literal: true

require "net/http"
require "uri"
require_relative "library"
require_relative "paths"
require_relative "source"

module Segue
  # Whether a track can be got at, before it's taken off the queue to play:
  # here, missing, or away.
  #
  # One that's missing is only that track, and there's nothing for it but to go
  # on to the next. Away is when the place it's kept can't be reached, a drive
  # that's been unplugged or a server that isn't running. That would be the same
  # for every other track, so going on would only lose them all.
  module Reach
    TIMEOUT = 5
    # Where drives turn up, by the directory each gets.
    DRIVE = %r{\A(?:/Volumes|/mnt|/media/[^/]+|/run/media/[^/]+)/[^/]+}

    module_function

    def of(track)
      return Segue::TrackCache.fetch(track) if Segue::Source.fetched?(track)

      where = Segue::Source.location(track)
      Segue::Source.local?(where) ? file(where, track) : url(where)
    end

    # The place rather than the track, for saying what can't be reached.
    def place(track)
      return Segue::Source.base if Segue::Source.fetched?(track)

      where = Segue::Source.location(track)
      return URI(Segue::Source.base).then { |uri| "#{uri.host}:#{uri.port}" } unless Segue::Source.local?(where)

      home(where, track) || File.dirname(where)
    end

    def file(path, track)
      return :here if File.exist?(path)

      home = home(path, track)
      home && gone?(home) ? :away : :missing
    end

    # The drive, or the collection for a library track that isn't on one.
    def home(path, track)
      path[DRIVE] || (root if track[:key])
    end

    def root
      return unless File.exist?(Segue::Paths.library)

      library = Segue::Library.new
      library.root.tap { library.close }
    end

    # Some leave an empty directory behind when they're unplugged.
    def gone?(directory)
      !File.directory?(directory) || Dir.empty?(directory)
    rescue SystemCallError
      true
    end

    # A server can be running and still not reach what it serves, as rclone does
    # with no internet, and then it's no better at the top than it is for a track.
    def url(where)
      code = ask(where)
      return :here if code.between?(200, 399)

      top = ask("#{Segue::Source.base.chomp("/")}/")
      top.between?(200, 399) || ([404, 410].include?(code) && top < 500) ? :missing : :away
    rescue SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError, Net::ProtocolError
      :away
    end

    # Only the first byte, and not even that from a server that would send the
    # lot: leaving from inside the block hangs up on it.
    def ask(where)
      uri = URI(where)
      request = Net::HTTP::Get.new(uri)
      request["Range"] = "bytes=0-0"
      request.basic_auth(*[uri.user, uri.password].map { |part| URI.decode_uri_component(part.to_s) }) if uri.user
      options = { use_ssl: uri.scheme == "https", open_timeout: TIMEOUT, read_timeout: TIMEOUT, max_retries: 0 }
      Net::HTTP.start(uri.host, uri.port, **options) do |http|
        http.request(request) { |response| return response.code.to_i }
      end
    end
  end
end
