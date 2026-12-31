# frozen_string_literal: true

require "stringio"
require "support/backblaze_fields"

RSpec.describe Segue::Undo, :sandboxed do
  let(:out) { StringIO.new }
  let(:key) { Segue::Backblaze::Key.new("id", "secret") }
  let(:made) { true }
  let(:files) do
    Array.new(2500) do |number|
      { "fileName" => "#{number / 2}.mp3", "fileId" => number.to_s, "contentLength" => 1000 }
    end
  end
  let(:lock) { Mutex.new }
  let(:preferences) { Segue::Preferences.new }

  before do
    Segue::Bucket.new("segue-test", key, key, made: made).save
    preferences[:publish] = "segueb2:segue-test"
    preferences[:setup] = "/music"
  end

  def answer(operation, body)
    BackblazeFields.check(operation, body)
    case operation
    when "b2_authorize_account"
      { accountId: "a", authorizationToken: "t", apiInfo: { storageApi: { apiUrl: "https://api.example", bucketId: "b" } } }
    when "b2_list_file_versions" then page(files.index { |file| file["fileId"] == body["startFileId"] } || 0)
    when "b2_delete_file_version" then files.reject! { |file| file["fileId"] == body["fileId"] } && {}
    end
  end

  def page(start)
    following = files[start + 1000]
    { files: files[start, 1000], nextFileName: following&.fetch("fileName"), nextFileId: following&.fetch("fileId") }
  end

  def transport(_method, url, _authorization, body)
    lock.synchronize { [200, answer(File.basename(url), body && JSON.parse(body)).to_json] }
  end

  def undo(answers, transport: method(:transport))
    described_class.new(input: StringIO.new(answers), out: out,
                        backblaze: ->(key) { Segue::Backblaze.new(key, transport: transport) }).run
  end

  it "empties the bucket, old versions and all, and forgets it" do
    undo("segue-test\n")

    expect(files).to be_empty
    expect(Segue::Bucket.load).to be_nil
    expect(preferences[:publish]).to be_nil
    expect(out.string).to include("2500 files, 3 MB", "segue-test is empty")
  end

  it "does nothing unless the bucket's name is typed" do
    expect { undo("yes\n") }.to raise_error(described_class::Failure, "nothing was changed")

    expect(files.length).to eq(2500)
    expect(Segue::Bucket.load.name).to eq("segue-test")
  end

  context "with a bucket that was there already" do
    let(:made) { false }

    it "leaves it alone, but can forget it" do
      undo("y\n")

      expect(files.length).to eq(2500)
      expect(Segue::Bucket.load).to be_nil
    end
  end

  it "can still forget a bucket that has gone" do
    gone = ->(*) { [401, { code: "unauthorized" }.to_json] }
    undo("n\n", transport: gone)
    expect(out.string).to include("Nothing in it was deleted")
    expect(Segue::Bucket.load).not_to be_nil

    undo("y\n", transport: gone)
    expect(Segue::Bucket.load).to be_nil
  end

  it "has nothing to undo when there was no setup" do
    Segue::Bucket.forget

    expect { undo("") }.to raise_error(described_class::Failure, /nothing to undo/)
  end
end
