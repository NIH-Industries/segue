# frozen_string_literal: true

require "digest"
require "fileutils"
require_relative "paths"
require_relative "preferences"
require_relative "rclone"
require_relative "source"

module Segue
  # Library tracks fetched whole from wherever rclone keeps the collection, so
  # mpv only ever plays a file that's here. What was played longest ago makes
  # way for more.
  module TrackCache
    LIMIT_GB = 20

    @locks = {}
    @guard = Mutex.new

    module_function

    # Named after the size too, so a track that has been replaced since is
    # fetched again once it's been scanned.
    def path(track)
      name = Digest::SHA256.hexdigest([track[:key], track[:size]].compact.join("\n"))
      File.join(Segue::Paths.tracks, "#{name}#{File.extname(track[:key])}")
    end

    def here?(track)
      !File.size?(path(track)).nil?
    end

    def touch(track)
      FileUtils.touch(path(track)) if here?(track)
    end

    # Here, missing or away, as Reach has it. This takes as long as the download
    # does. Whoever asks for one that's already on its way waits for that.
    def fetch(track, log: ->(message) { warn "#{Time.now} #{message}" })
      lock(path(track)).synchronize do
        next :here if here?(track)
        next :here if download(track)

        # It might be everything that's gone rather than only this.
        Segue::Rclone.anything?(Segue::Source.base) ? :missing : :away
      end
    rescue Segue::Rclone::Failure, SystemCallError => e
      log.call("couldn't fetch #{track[:key]}: #{e.message}")
      :away
    end

    # Moved into place once it has all arrived, so half a track is never played.
    def download(track)
      file = path(track)
      scratch = "#{file}.part"
      return false unless Segue::Rclone.copy(Segue::Source.address(track), scratch) && File.size?(scratch)

      # It arrives with the time it was last changed, rather than now.
      FileUtils.touch scratch
      FileUtils.mv scratch, file
      sweep
      true
    ensure
      FileUtils.rm_rf scratch
    end

    def sweep(limit = limit_bytes)
      total = 0
      files.sort_by { |_, stat| stat.mtime }.reverse_each do |file, stat|
        total += stat.size
        FileUtils.rm_f file if total > limit
      end
    end

    def files
      Dir.glob(File.join(Segue::Paths.tracks, "*")).filter_map do |file|
        [file, File.stat(file)]
      rescue Errno::ENOENT
        nil
      end
    end

    def limit_bytes
      ((Segue::Preferences.new[:cache_gb] || LIMIT_GB).to_f * 1_000_000_000).to_i
    end

    def lock(name)
      @guard.synchronize { @locks[name] ||= Mutex.new }
    end
  end
end
