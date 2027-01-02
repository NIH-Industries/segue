# frozen_string_literal: true

require "json"
require "net/http"
require "open3"
require "uri"
require_relative "publisher"

module Segue
  # Whether the app could play from an address or an S3 bucket, by fetching the
  # first thing that it would. Says what's wrong, or nothing if it's all right.
  module AppCheck
    LIBRARY = "#{Segue::Publisher::DIRECTORY}/#{Segue::Publisher::MANIFEST}".freeze
    # Never there for long, and publishing would clear it away if it were left.
    TRIAL = "#{Segue::Publisher::DIRECTORY}/key-check".freeze
    REMOTE = "segueapp"
    TIMEOUT = 15
    ONCE = ["--retries", "1", "--low-level-retries", "1",
            "--contimeout", "#{TIMEOUT}s", "--timeout", "#{TIMEOUT}s"].freeze
    INSECURE = "The app only uses http for a server at home, so that has to be https"
    MISSING = "There's no library there. It should be the folder that has your music in it"

    module_function

    def problem(source)
      source.kind == "s3" ? s3(source.values) : web(source.values)
    end

    def web(values)
      uri = URI("#{values[:address]}/#{LIBRARY}")
      return INSECURE if uri.scheme == "http" && !home?(uri.host)

      answer(fetch(uri, values))
    rescue URI::Error
      "That isn't an address"
    rescue SystemCallError, SocketError, IOError, Timeout::Error, OpenSSL::SSL::SSLError => e
      "Couldn't reach it: #{e.message}"
    end

    # Names that only mean something on one network, and numbers, which are all
    # that the app is allowed to use http for.
    def home?(host)
      !host.include?(".") || host.end_with?(".local") || host.match?(/\A[\d.]+\z/) || host.start_with?("[")
    end

    def fetch(uri, values)
      request = Net::HTTP::Get.new(uri)
      request.basic_auth(values[:user].to_s, values[:password].to_s) if values[:user] || values[:password]
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: TIMEOUT,
                                          read_timeout: TIMEOUT) { |http| http.request(request) }
    end

    def answer(response)
      case response.code.to_i
      when 200 then MISSING unless library?(response.body)
      when 300..399 then "It sends you on to #{response["location"]}, so use that address"
      when 401, 403 then "It didn't accept that name and password"
      when 404, 410 then MISSING
      else "It answered #{response.code}"
      end
    end

    # Rather than a page to sign in on.
    def library?(text)
      JSON.parse(text).is_a?(Hash)
    rescue JSON::ParserError
      false
    end

    # A phone is easily lost, so a key that can change things isn't one to put
    # there. The only way to find out is to try.
    def s3(values)
      found, complaint, status = rclone(values, "cat", LIBRARY)
      return "That didn't work: #{reason(complaint)}" unless status.success?
      return MISSING unless library?(found)

      _, _, status = rclone(values, "rcat", TRIAL, input: "segue was seeing if this key can write")
      return unless status.success?

      rclone(values, "deletefile", TRIAL)
      "That key can change your music, so it's not one to put on a phone"
    end

    def rclone(values, command, path, input: "")
      Open3.capture3(environment(values), "rclone", command, "#{REMOTE}:#{values[:bucket]}/#{path}", *ONCE,
                     stdin_data: input)
    end

    # Out of sight of anything that lists what's running.
    def environment(values)
      { type: "s3", provider: "Other", endpoint: values[:server], region: values[:region],
        access_key_id: values[:id], secret_access_key: values[:key], no_check_bucket: "true" }
        .transform_keys { |name| "RCLONE_CONFIG_#{REMOTE.upcase}_#{name.upcase}" }
    end

    # What the server said, without everything that rclone puts before it.
    def reason(complaint)
      last = complaint.lines.map(&:strip).reject(&:empty?).last.to_s
      last.sub(/\A.*(?:api error |last error was: )/, "").chomp(".")
    end
  end
end
