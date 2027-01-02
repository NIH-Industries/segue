# frozen_string_literal: true

require_relative "queue"
require_relative "reach"
require_relative "source"

module Segue
  # Hands the player its next track, and keeps the queue as it is when the place
  # they're kept can't be reached - looking again every so often until it can.
  class Supply
    RETRY_SECONDS = 10

    # What's wrong, for the screen to show.
    attr_reader :notice

    def initialize(clock:, log: ->(message) { warn "#{Time.now} #{message}" })
      @clock = clock
      @log = log
      @queue = Segue::Queue.new
      @again = nil
    end

    def next
      return if away? && !back?

      track = @queue.next { |candidate| judge(candidate) }
      # Nothing left to be waiting for.
      @notice = @again = nil if track.nil? && Segue::Queue.entries.empty?
      track
    end

    def away?
      !@again.nil?
    end

    # Rather than waiting for the next look.
    def hurry
      @again &&= @clock.call
    end

    private

    def judge(track)
      verdict = Segue::Reach.of(track)
      return instead(track) if verdict == :away && here_as_well?(track)

      case verdict
      when :here then clear
      when :missing then @log.call("skipped #{Segue::Source.location(track)}, which isn't there")
      when :away then wait_for(Segue::Reach.place(track))
      end
      verdict
    end

    # A library track has the same key in both, so the collection will do when
    # it's attached and the server isn't answering.
    def here_as_well?(track)
      !Segue::Source.local?(Segue::Source.location(track)) && File.file?(track[:path].to_s)
    end

    def instead(track)
      say "can't reach #{Segue::Reach.place(track)} - playing from the drive"
      track[:local] = true
      @again = nil
      :here
    end

    def wait_for(place)
      say "can't reach #{place} - keeping the queue until it's back"
      @again = @clock.call + RETRY_SECONDS
    end

    # Looks on a thread, since a server that's gone quiet takes a while to give
    # up on, and the keys and the screen have to keep going meanwhile.
    def back?
      return true unless (track = Segue::Queue.peek)

      @look ||= look_for(track) if @clock.call >= @again
      return false if @look.nil? || @look.alive?

      verdict = @look.value
      @look = nil
      @again = @clock.call + RETRY_SECONDS if verdict == :away
      verdict != :away
    end

    def look_for(track)
      Thread.new { here_as_well?(track) ? :here : Segue::Reach.of(track) }
    end

    def clear
      @log.call("it can be reached again") if @notice
      @notice = @again = nil
    end

    # Once, rather than for every track or every look.
    def say(notice)
      @log.call(notice) unless notice == @notice
      @notice = notice
    end
  end
end
