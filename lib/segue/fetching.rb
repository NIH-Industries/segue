# frozen_string_literal: true

require_relative "track_cache"

module Segue
  # Fetches the next track on a thread, so that the player can carry on with
  # the one before it meanwhile.
  class Fetching
    RETRY_SECONDS = 10

    def initialize(clock)
      @clock = clock
    end

    # Starts fetching a track, unless it's here, on its way, or only just failed.
    def prepare(track)
      return if Segue::TrackCache.here?(track)

      name = Segue::TrackCache.path(track)
      return if @name == name && !stale?

      @name = name
      @failed_at = nil
      @thread = Thread.new { Segue::TrackCache.fetch(track) }
    end

    # What came of it, which is only told once so that asking again tries again.
    def verdict(track)
      return :here if Segue::TrackCache.here?(track)

      prepare(track)
      return :fetching if @thread.alive?

      @name = nil
      @thread.value
    end

    private

    def stale?
      return false if @thread.alive?

      @failed_at ||= @clock.call
      @clock.call - @failed_at >= RETRY_SECONDS
    end
  end
end
