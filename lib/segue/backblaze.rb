# frozen_string_literal: true

require "json"
require "net/http"
require "openssl"

module Segue
  # As much of Backblaze's own api as it takes to make somewhere private to
  # keep a collection, and the keys to it. Files are left to rclone.
  class Backblaze
    class Failure < StandardError; end

    API = "https://api.backblazeb2.com"
    PRIVATE = "allPrivate"
    PAGE = 1000
    # Everything a sync does, and nothing to do with any other bucket.
    UPLOADING = %w[listBuckets readBuckets listFiles readFiles writeFiles deleteFiles].freeze
    PLAYING = %w[listBuckets listFiles readFiles].freeze
    # Deleted and replaced files are kept for a while, but not paid for forever.
    KEEP_DELETED = [{ daysFromHidingToDeleting: 30, daysFromUploadingToHiding: nil, fileNamePrefix: "" }].freeze

    PROBLEMS = {
      "bad_auth_token" => "Backblaze didn't accept that key",
      "unauthorized" => "Backblaze didn't accept that key, or it isn't allowed to do this",
      "duplicate_bucket_name" => "someone else already has a bucket with that name",
      "too_many_buckets" => "your Backblaze account can't have any more buckets"
    }.freeze

    Key = Struct.new(:id, :secret)

    attr_reader :key

    def initialize(key, transport: method(:request))
      @key = key
      @transport = transport
      basic = ["#{key.id}:#{key.secret}"].pack("m0")
      @account = call(:get, "#{API}/b2api/v3/b2_authorize_account", "Basic #{basic}")
      @storage = @account.dig("apiInfo", "storageApi") or raise Failure, "that key isn't one for B2 storage"
    end

    # Whether it can make buckets and keys, as the master key can.
    def runs_account?
      @storage["bucketId"].nil? && allows?(%w[listBuckets writeBuckets writeKeys])
    end

    def uploads?
      allows?(%w[listBuckets listFiles readFiles writeFiles])
    end

    def plays?
      allows?(PLAYING)
    end

    def writes?
      @storage["capabilities"].to_a.any? { |capability| capability.start_with?("write", "delete") }
    end

    # The name of the only bucket it's for, if there is only one.
    def only_bucket
      @storage["bucketName"]
    end

    # The bucket's id, and whether it was made just now. One of the account's own
    # is used again, so that being stopped part way doesn't matter, but never
    # one that anyone can read.
    def bucket(name)
      existing = find(name)
      found = existing || post("b2_create_bucket", **account, bucketName: name, bucketType: PRIVATE,
                                                              lifecycleRules: KEEP_DELETED)
      return [found["bucketId"], existing.nil?] if found["bucketType"] == PRIVATE

      raise Failure, "#{name} is public, so anyone could copy your music - make it private on Backblaze's site first"
    end

    def private_buckets
      found = post("b2_list_buckets", **account)["buckets"].select { |bucket| bucket["bucketType"] == PRIVATE }
      found.sort_by { |bucket| bucket["bucketName"] }
    end

    def make_key(name, bucket_id, capabilities)
      made = post("b2_create_key", **account, keyName: name, bucketId: bucket_id, capabilities: capabilities)
      Key.new(made["applicationKeyId"], made["applicationKey"])
    end

    # Everything in the only bucket it's for, with the versions Backblaze keeps
    # of what was deleted or replaced, which don't show but do count.
    def versions
      found = []
      from = {}
      loop do
        page = post("b2_list_file_versions", bucketId: @storage["bucketId"], maxFileCount: PAGE, **from)
        found.concat(page["files"])
        return found unless page["nextFileName"]

        from = { startFileName: page["nextFileName"], startFileId: page["nextFileId"] }
      end
    end

    def delete(version)
      post("b2_delete_file_version", fileName: version["fileName"], fileId: version["fileId"])
    end

    private

    def allows?(wanted)
      (wanted - @storage["capabilities"].to_a).empty?
    end

    def find(name)
      post("b2_list_buckets", **account, bucketName: name)["buckets"].first
    end

    def post(operation, **body)
      call(:post, "#{@storage["apiUrl"]}/b2api/v3/#{operation}", @account["authorizationToken"], body)
    end

    # For what's done to the account. Backblaze refuses anything it doesn't
    # expect, and doesn't expect this for what's done to files.
    def account
      { accountId: @account["accountId"] }
    end

    def call(method, url, authorization, body = nil)
      status, text = @transport.call(method, url, authorization, body&.to_json)
      answer = JSON.parse(text)
      return answer if status == 200

      raise Failure, PROBLEMS.fetch(answer["code"]) { "Backblaze said: #{answer["message"] || status}" }
    rescue JSON::ParserError
      raise Failure, "Backblaze isn't making sense (#{status}) - try again later"
    end

    def request(method, url, authorization, body)
      uri = URI(url)
      request = (method == :get ? Net::HTTP::Get : Net::HTTP::Post).new(uri, "Authorization" => authorization)
      request.body = body
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 15, read_timeout: 30) do |http|
        http.request(request)
      end
      [response.code.to_i, response.body]
    rescue SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
      raise Failure, "couldn't reach Backblaze: #{e.message}"
    end
  end
end
