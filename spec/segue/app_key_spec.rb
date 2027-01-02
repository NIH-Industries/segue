# frozen_string_literal: true

require "stringio"
require "support/backblaze_fields"

RSpec.describe Segue::AppKey, :sandboxed do
  let(:out) { StringIO.new }
  let(:requests) { [] }
  let(:storage) { { capabilities: %w[listBuckets writeBuckets writeKeys] } }
  let(:buckets) do
    [{ bucketId: "2", bucketName: "music", bucketType: "allPrivate" },
     { bucketId: "3", bucketName: "photos", bucketType: "allPublic" },
     { bucketId: "1", bucketName: "backups", bucketType: "allPrivate" }]
  end
  let(:kept) { Segue::Backblaze::Key.new("up", "up-secret") }

  before { stub_const("Segue::AppGuide::APP", "/nowhere/Segue.app") }

  def answer(operation, body)
    BackblazeFields.check(operation, body)
    case operation
    when "b2_authorize_account"
      { accountId: "a", authorizationToken: "t", apiInfo: { storageApi: { apiUrl: "https://api.example", **storage } } }
    when "b2_list_buckets" then { buckets: buckets }
    when "b2_create_key" then { applicationKeyId: "new-id", applicationKey: "new-secret" }
    end
  end

  def transport(_method, url, _authorization, body)
    body &&= JSON.parse(body)
    requests << [File.basename(url), body]
    [200, answer(File.basename(url), body).to_json]
  end

  def run(*answers)
    described_class.new(input: StringIO.new(answers.map { |line| "#{line}\n" }.join), out: out,
                        backblaze: ->(key) { Segue::Backblaze.new(key, transport: method(:transport)) }).run
  end

  def made
    requests.to_h["b2_create_key"]
  end

  it "makes a read-only key to the bucket that's chosen, named after the device" do
    run("y", "master", "master-secret", "2", "Mark's iPad")

    expect(made).to include("bucketId" => "2", "keyName" => "segue-mark-s-ipad",
                            "capabilities" => %w[listBuckets listFiles readFiles])
    expect(out.string).to include("1. backups", "2. music", "new-secret")
    expect(out.string).not_to match(/photos|master-secret/)
    expect(Segue::Bucket.load).to be_nil
  end

  it "offers the bucket that music already goes to" do
    Segue::Preferences.new[:publish] = "b2:music/collection"
    run("y", "master", "master-secret", "", "")

    expect(made).to include("bucketId" => "2", "keyName" => "segue-app")
  end

  it "has setup show the new key from then on, and go on uploading with the old one" do
    Segue::Bucket.new("music", kept, Segue::Backblaze::Key.new("lost", "lost-secret"), made: true).save
    run("y", "master", "master-secret", "2", "")

    expect(Segue::Bucket.load).to have_attributes(playing: Segue::Backblaze::Key.new("new-id", "new-secret"),
                                                  uploading: kept, made?: true)
  end

  it "asks how to get at music that isn't in Backblaze, and makes nothing" do
    Segue::Preferences.new[:publish] = "/Volumes/nas/music"
    allow(Segue::AppCheck).to receive(:problem)
    run("2", "s3.example", "", "music", "id", "secret")

    expect(requests).to be_empty
    expect(out.string).to match(/change the source to S3.*Secret access key  secret/m)
  end

  context "with a key made by hand" do
    let(:storage) { { capabilities: %w[listBuckets listFiles readFiles], bucketId: "2", bucketName: "music" } }

    it "shows the code for that, and makes nothing" do
      run("n", "mine", "mine-secret")

      expect(out.string).to include("On https://secure.backblaze.com/app_keys.htm add a key", "mine-secret")
      expect(made).to be_nil
    end
  end

  context "with a key made by hand that could change things" do
    let(:storage) do
      { capabilities: %w[listBuckets listFiles readFiles writeFiles], bucketId: "2", bucketName: "music" }
    end

    it "won't show a code for it" do
      expect { run("n", "mine", "mine-secret", "n") }.to raise_error(described_class::Failure, "nothing was changed")
      expect(out.string).to include("can change your music")
      expect(out.string).not_to include("mine-secret")
    end
  end
end
