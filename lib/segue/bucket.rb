# frozen_string_literal: true

require "fileutils"
require "yaml"
require_relative "backblaze"
require_relative "paths"

module Segue
  # The bucket that segue setup made, and the keys to it. They stay in a file
  # only its owner can read, and reach rclone through its environment, so its
  # own config is left alone and they are never in a list of what's running.
  class Bucket
    REMOTE = "segueb2"

    attr_reader :name, :uploading, :playing, :made
    alias made? made

    def self.load
      saved = YAML.load_file(Segue::Paths.bucket)
      new(saved[:name], Segue::Backblaze::Key.new(*saved[:uploading]),
          saved[:playing] && Segue::Backblaze::Key.new(*saved[:playing]),
          made: saved.fetch(:made) { !saved[:playing].nil? })
    rescue Errno::ENOENT
      nil
    end

    # What rclone needs to know, which is nothing when it was set up by hand.
    def self.environment
      load&.environment || {}
    end

    def initialize(name, uploading, playing = nil, made: false)
      @name = name
      @uploading = uploading
      @playing = playing
      # Rather than one that was already there, with who knows what in it.
      @made = made
    end

    def save
      path = Segue::Paths.bucket
      File.open(path, File::WRONLY | File::CREAT | File::TRUNC, 0o600) do |file|
        file.chmod 0o600
        file.write({ name: name, uploading: uploading.to_a, playing: playing&.to_a, made: made }.to_yaml)
      end
      self
    end

    def self.forget
      FileUtils.rm_f Segue::Paths.bucket
    end

    def remote
      "#{REMOTE}:#{name}"
    end

    def environment
      prefix = "RCLONE_CONFIG_#{REMOTE.upcase}"
      { "#{prefix}_TYPE" => "b2", "#{prefix}_ACCOUNT" => uploading.id, "#{prefix}_KEY" => uploading.secret }
    end
  end
end
