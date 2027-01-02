# frozen_string_literal: true

require "sqlite3"
require_relative "analysis"
require_relative "paths"
require_relative "waveform"

module Segue
  # The waveform of every track that has been listened to, by library key, or
  # by path for one queued from a file. In a database of its own so that the
  # library, which a phone fetches whole, doesn't grow for them.
  class Waveforms
    SCHEMA = <<~SQL
      PRAGMA journal_mode = WAL;
      CREATE TABLE IF NOT EXISTS waveforms (key TEXT PRIMARY KEY, seconds REAL NOT NULL, shape BLOB NOT NULL);
    SQL

    # Only a store that already exists, as there is nothing to draw without.
    def self.existing
      new if File.exist?(Segue::Paths.waveforms)
    end

    def initialize(path = Segue::Paths.waveforms)
      @db = SQLite3::Database.new(path)
      @db.busy_timeout = 1000
      @db.execute_batch SCHEMA
    end

    def find(key)
      seconds, shape = @db.get_first_row("SELECT seconds, shape FROM waveforms WHERE key = ?", [key])
      Segue::Waveform.new(seconds, shape.bytes) if shape
    end

    # Nothing heard leaves nothing to draw, whatever there was before.
    def record(key, levels)
      waveform = Segue::Waveform.from(levels)
      return @db.execute("DELETE FROM waveforms WHERE key = ?", [key]) unless waveform

      @db.execute "INSERT OR REPLACE INTO waveforms (key, seconds, shape) VALUES (?, ?, ?)",
                  [key, waveform.seconds, SQLite3::Blob.new(waveform.shape.pack("C*"))]
    end
  end
end
