# frozen_string_literal: true

require "open3"
require "yaml"
require_relative "app_check"
require_relative "app_source"
require_relative "paths"

module Segue
  # How the app gets at a collection that isn't kept in Backblaze. That can't be
  # told from where it's uploaded to, as a folder on a computer at home is
  # written to one way and played from another, so it has to be asked.
  #
  # The answer is kept where only its owner can read it, so it's asked once.
  class AppPlace
    WEB = "A web address, such as rclone serve or WebDAV"
    S3 = "S3, or anything that works like it"
    LATER = "Not yet"
    REGION = "us-east-1"

    def initialize(prompt, remote)
      @prompt = prompt
      @remote = remote.to_s
    end

    # Not for a name that rclone doesn't know, which leaves it as it always was.
    def elsewhere?
      return false if @remote.empty?
      return true unless name

      !["b2", nil].include?(config["type"])
    end

    # What was said last time, if it's still going to the same place.
    def saved
      kept = YAML.load_file(Segue::Paths.app, permitted_classes: [Symbol])
      Segue::AppSource.new(kept[:kind], kept[:values]) if kept[:remote] == @remote && kept[:kind]
    rescue Errno::ENOENT
      nil
    end

    # Whether it's been asked, even if the answer was not yet.
    def asked?
      YAML.load_file(Segue::Paths.app, permitted_classes: [Symbol])[:remote] == @remote
    rescue Errno::ENOENT
      false
    end

    # Gives back nothing if it's left for later.
    def ask
      @prompt.say "", "Your music goes to #{@remote}. How will the app get at it?"
      case @prompt.choose([WEB, S3, LATER], default: s3? ? 1 : 0)
      when 0 then settle { web }
      when 1 then settle { s3 }
      else save(nil)
      end
    end

    private

    # Until there's one that works.
    def settle
      loop do
        source = yield
        problem = Segue::AppCheck.problem(source)
        return save(source) unless problem

        @prompt.say "#{problem}."
        next if @prompt.agree?("Try again?", default: true)

        save(saved)
        return nil
      end
    end

    def web
      @prompt.say "", "It should be the folder your music is in, and ask for a name and password."
      address = address(@prompt.ask("Address?"))
      unless @prompt.agree?("Does it ask for a password?", default: true)
        return Segue::AppSource.new("web", address: address)
      end

      Segue::AppSource.new("web", address: address, user: @prompt.ask("Name?"), password: @prompt.secret("Password?"))
    end

    def s3
      @prompt.say "", "Make a key for the app that can only read, and only from that bucket.", ""
      Segue::AppSource.new("s3", server: address(@prompt.ask("Server?", server)),
                                 region: @prompt.ask("Region?", config["region"] || REGION),
                                 bucket: @prompt.ask("Bucket?", (@remote[/:(.+)/, 1]&.chomp("/") if s3?)),
                                 id: @prompt.ask("Access key ID?"), key: @prompt.secret("Secret access key?"))
    end

    # As the app would take it.
    def address(typed)
      typed = "https://#{typed}" unless typed.include?("://")
      typed.sub(%r{/+\z}, "")
    end

    # Amazon's needn't be given to rclone, as it works it out.
    def server
      return unless s3?

      config["endpoint"] || (config["provider"] == "AWS" && "s3.#{config["region"] || REGION}.amazonaws.com") || nil
    end

    def s3?
      config["type"] == "s3"
    end

    def name
      @remote[%r{\A([^:/]+):}, 1]
    end

    # Only what's needed of what rclone knows about it, which includes its keys.
    def config
      @config ||= begin
        shown, = name ? Open3.capture2("rclone", "config", "show", name, err: File::NULL) : ""
        shown.scan(/^(type|provider|endpoint|region) = (.+)$/).to_h
      end
    rescue Errno::ENOENT
      @config = {}
    end

    def save(source)
      File.open(Segue::Paths.app, File::WRONLY | File::CREAT | File::TRUNC, 0o600) do |file|
        file.chmod 0o600
        file.write({ remote: @remote, kind: source&.kind, values: source&.values }.to_yaml)
      end
      source
    end
  end
end
