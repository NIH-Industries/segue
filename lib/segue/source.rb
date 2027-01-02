# frozen_string_literal: true

require "erb"
require_relative "preferences"
require_relative "rclone"

module Segue
  # Where a track's bytes actually come from.
  #
  # The library keys every track by its path relative to the root it was
  # scanned from, which is also what an object store holds it under - so
  # pointing segue at a url serving that same tree is the whole of what it
  # takes to play a collection that isn't on this machine. mpv loads a url
  # exactly as it loads a path, so nothing below this knows the difference.
  #
  # Somewhere that rclone knows, such as a bucket, has no url to give mpv. Tracks
  # are fetched from there first, and played from where they're kept here.
  #
  # A track with no key - queued from a file rather than found in the library -
  # is always played from where it sits. So is one marked local, when the url
  # can't be reached and the collection happens to be here.
  module Source
    # A name that rclone knows and a colon, but not a url.
    RCLONE = %r{\A(?!https?://)[^/]+:}i

    module_function

    def base
      value = Segue::Preferences.new[:remote].to_s
      value unless value.empty?
    end

    def location(track, remote = base)
      return track[:path].to_s unless elsewhere?(track, remote)
      return Segue::TrackCache.path(track) if rclone?(remote)

      "#{remote.chomp("/")}/#{escape(track[:key])}"
    end

    # Whether it comes from the remote rather than from where it was scanned.
    def elsewhere?(track, remote = base)
      !!(remote && track[:key] && !track[:local])
    end

    # Whether it has to be fetched before it can be played.
    def fetched?(track, remote = base)
      elsewhere?(track, remote) && rclone?(remote)
    end

    def rclone?(remote)
      remote.to_s.match?(RCLONE)
    end

    # Where it is for a person, or for rclone.
    def address(track, remote = base)
      fetched?(track, remote) ? Segue::Rclone.join(remote, track[:key]) : location(track, remote)
    end

    def local?(location)
      !location.to_s.start_with?("http://", "https://")
    end

    # Track names are full of spaces, hashes, ampersands and question marks,
    # any of which would end the url early or start a fragment. Escaping runs
    # per segment so the separators between them survive it.
    def escape(key)
      key.split("/").map { |segment| ERB::Util.url_encode(segment) }.join("/")
    end
  end
end

require_relative "track_cache"
