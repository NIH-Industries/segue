# frozen_string_literal: true

require "digest"
require "uri"

module Segue
  # Somewhere the app can play from, and what it needs to get at it.
  #
  # The link is what goes in the code for a phone's camera to read, and is the
  # same one that the app makes for itself:
  #
  #   segue://source?kind=backblaze&id=<key ID>&key=<application key>
  #   segue://source?kind=s3&server=<address>&region=<region>&bucket=<name>&id=<key ID>&key=<secret>
  #   segue://source?kind=web&address=<address>&user=<name>&password=<password>
  class AppSource
    TITLES = { "backblaze" => "Backblaze B2", "s3" => "S3", "web" => "Web address" }.freeze
    LABELS = {
      "backblaze" => { id: "Key ID", key: "Application key" },
      "s3" => { server: "Server", region: "Region", bucket: "Bucket", id: "Access key ID", key: "Secret access key" },
      "web" => { address: "Address", user: "Name", password: "Password" }
    }.freeze

    attr_reader :kind, :values

    def self.backblaze(key)
      new("backblaze", id: key.id, key: key.secret)
    end

    # What isn't needed can be left empty.
    def initialize(kind, values)
      @kind = kind
      @values = LABELS.fetch(kind).keys.to_h { |name| [name, values[name].to_s] }.reject { |_, value| value.empty? }
    end

    def link
      pairs = { kind: kind, **values }.map { |name, value| "#{name}=#{URI.encode_uri_component(value)}" }
      "segue://source?#{pairs.join("&")}"
    end

    # What the app calls it in its settings.
    def title
      TITLES.fetch(kind)
    end

    # To type in, as the app names them.
    def fields
      values.transform_keys { |name| LABELS.fetch(kind).fetch(name) }
    end

    # Tells one from another without giving it away.
    def id
      kind == "backblaze" ? values[:id] : Digest::SHA256.hexdigest(link)
    end
  end
end
