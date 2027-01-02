# frozen_string_literal: true

require "stringio"
require "support/backblaze_fields"

# Real ffmpeg and rclone, with a directory for a bucket and Backblaze made up.
RSpec.describe Segue::Setup, :sandboxed do
  let(:out) { StringIO.new }
  let(:requests) { [] }
  let(:capabilities) { %w[listBuckets writeBuckets writeKeys listFiles readFiles writeFiles] }
  let(:existing) { [] }
  let(:restricted) { {} }

  around do |example|
    Dir.mktmpdir("segue-setup") do |dir|
      @root = File.join(dir, "My Music")
      @bucket = File.join(dir, "bucket")
      FileUtils.mkdir_p [@root, @bucket]
      example.run
    end
  end

  before do
    make_track("one.mp3")
    allow($stdout).to receive(:write)
    stub_const("Segue::AppGuide::APP", "/nowhere/Segue.app")
    prefix = "RCLONE_CONFIG_SEGUEB2"
    allow(Segue::Bucket).to receive(:environment)
      .and_return("#{prefix}_TYPE" => "alias", "#{prefix}_REMOTE" => File.dirname(@bucket))
  end

  def make_track(name)
    system("ffmpeg", "-v", "error", "-f", "lavfi", "-i", "sine=duration=2", File.join(@root, name), exception: true)
  end

  def answer(operation, body)
    BackblazeFields.check(operation, body)
    case operation
    when "b2_authorize_account"
      storage = { apiUrl: "https://api.example", capabilities: capabilities, **restricted }
      { accountId: "account", authorizationToken: "token", apiInfo: { storageApi: storage } }
    when "b2_list_buckets" then { buckets: existing }
    when "b2_create_bucket" then { bucketId: "id", bucketType: body["bucketType"] }
    when "b2_create_key" then { applicationKeyId: "#{body["keyName"]}-id", applicationKey: "#{body["keyName"]}-secret" }
    end
  end

  def transport(_method, url, _authorization, body)
    operation = File.basename(url)
    requests << [operation, body && JSON.parse(body)]
    [200, answer(operation, body && JSON.parse(body)).to_json]
  end

  def setup(*answers)
    backblaze = ->(key) { Segue::Backblaze.new(key, transport: method(:transport)) }
    described_class.new(Segue::Library.new, input: StringIO.new(answers.map { |line| "#{line}\n" }.join),
                                            out: out, backblaze: backblaze).run
  end

  def bucket
    Dir.glob("**/*", File::FNM_DOTMATCH, base: @bucket).select { |name| File.file?(File.join(@bucket, name)) }
  end

  it "gets a collection from a folder to the app, and listens to it last" do
    setup(@root, "y", "master", "master-secret", "bucket", "y")

    expect(bucket).to include("one.mp3", ".segue/manifest.json")
    expect(out.string).to include("segue-app-id", "segue-app-secret")
    expect(out.string.index("segue-app-secret")).to be < out.string.index("1/1 analysed")
    expect(Segue::Library.new.unanalysed(Segue::Analyser::VERSION)).to be_empty
  end

  it "makes a private bucket, and keys that reach nothing else" do
    setup(@root, "y", "master", "master-secret", "bucket", "y")

    made = requests.to_h { |operation, body| [body&.fetch("keyName", nil) || operation, body] }
    expect(made["b2_create_bucket"]).to include("bucketName" => "bucket", "bucketType" => "allPrivate")
    expect(made["segue-upload"]).to include("bucketId" => "id")
    expect(made["segue-app"]).to include("bucketId" => "id", "capabilities" => %w[listBuckets listFiles readFiles])
  end

  it "keeps the lesser keys where only their owner can read them, and never the master key" do
    setup(@root, "y", "master", "master-secret", "bucket", "y")

    expect(File.stat(Segue::Paths.bucket).mode & 0o777).to eq(0o600)
    files = Dir.glob("#{Segue::Paths.home}/**/*").select { |path| File.file?(path) }
    kept = files.map { |path| File.binread(path) }.join
    expect(kept).to include("segue-upload-secret")
    expect(kept + out.string).not_to include("master-secret")
    expect(out.string).not_to include("segue-upload-secret")
  end

  it "asks for nothing the second time, and sends only what's new" do
    setup(@root, "y", "master", "master-secret", "bucket", "y")
    make_track("two.mp3")
    requests.clear
    setup

    expect(bucket).to include("one.mp3", "two.mp3")
    expect(requests).to be_empty
  end

  it "uploads nothing unless that's agreed to" do
    File.write(File.join(@root, "diary.txt"), "private")
    setup(@root, "y", "master", "master-secret", "bucket", "n")

    expect(out.string).to include("1 tracks, and 1 other files")
    expect(bucket).to be_empty
  end

  it "doesn't forget another collection without asking" do
    library = Segue::Library.new
    library.root = "/Volumes/music"
    library.upsert(key: "a.mp3", title: "a", artist: "a", album: "b", albumartist: nil, length: 5, number: nil,
                   date: nil, size: 1, mtime: 1, generation: 1)

    expect { setup(@root, "") }.to raise_error(described_class::Failure, "nothing was changed")
    expect(Segue::Library.new.root).to eq("/Volumes/music")
    expect(Segue::Library.new.count).to eq(1)
  end

  it "won't take a home folder, and understands one dragged into the terminal" do
    setup("/nowhere", Dir.home, "#{@root.gsub(" ", "\\ ")} ", "y", "master", "master-secret", "bucket", "y")

    expect(out.string).to include("no folder at /nowhere", "only music in it")
    expect(Segue::Library.new.root).to eq(@root)
  end

  it "goes on using a bucket that was set up by hand" do
    Segue::Preferences.new[:publish] = @bucket
    setup(@root, "y", "3")

    expect(bucket).to include("one.mp3")
    expect(requests).to be_empty
    expect(File).not_to exist(Segue::Paths.bucket)
  end

  it "asks only once how the app gets at music kept elsewhere" do
    Segue::Preferences.new[:publish] = @bucket
    setup(@root, "y", "3")
    setup

    expect(out.string.scan("How will the app get at it?").length).to eq(1)
    expect(out.string.scan("segue setup key shows a code").length).to eq(2)
  end

  it "shows what to give the app again, for music kept elsewhere" do
    Segue::Preferences.new[:publish] = @bucket
    allow(Segue::AppCheck).to receive(:problem)
    setup(@root, "y", "1", "music.example", "y", "me", "pass word")
    out.truncate(0)
    setup

    expect(out.string).to match(%r{change the source to Web address.*https://music.example.*me.*pass word}m)
  end

  context "when the bucket is public" do
    let(:existing) { [{ bucketId: "id", bucketType: "allPublic" }] }

    it "won't use it" do
      expect { setup(@root, "y", "master", "master-secret", "bucket", "n") }
        .to raise_error(Segue::Backblaze::Failure, /is public/)
      expect(bucket).to be_empty
    end
  end

  it "says what it will do in Backblaze before asking for the key to it" do
    setup(@root, "y", "master", "master-secret", "bucket", "y")

    expect(out.string).to match(/private bucket.*segue-upload.*segue-app.*Should segue do that.*Key ID/m)
  end

  context "with a bucket and keys made by hand" do
    let(:existing) { [{ bucketId: "id", bucketType: "allPrivate" }] }
    let(:reading) { %w[listBuckets listFiles readFiles] }
    let(:theirs) do
      only = { bucketId: "id", bucketName: "bucket" }
      { "up" => [reading + %w[writeFiles deleteFiles], only], "app" => [reading, only],
        "wide" => [reading + %w[writeFiles], {}], "other" => [reading, { bucketId: "x", bucketName: "elsewhere" }] }
    end

    def transport(method, url, authorization, body)
      if authorization.start_with?("Basic ")
        @allowed, @only = theirs.fetch(authorization.delete_prefix("Basic ").unpack1("m").split(":").first)
      end
      super
    end

    def capabilities = @allowed
    def restricted = @only

    it "uses them, and makes nothing" do
      setup(@root, "n", "up", "up-secret", "app", "app-secret", "y")

      expect(bucket).to include("one.mp3")
      expect(requests.map(&:first)).not_to include("b2_create_key", "b2_create_bucket")
      expect(out.string).to include("2. On https://secure.backblaze.com/app_keys.htm add two", "app-secret")
      expect(Segue::Bucket.load).to have_attributes(name: "bucket", made?: false)
    end

    it "wants keys that reach only the one bucket, and that can't change anything for the app" do
      setup(@root, "n", "wide", "s", "y", "app", "s", "y", "up", "s", "up", "s", "y", "other", "s", "y", "app", "s",
            "y", "n")

      expect(out.string).to include("isn't limited to one bucket", "needs Read and Write", "can change your music",
                                    "isn't limited to bucket")
      expect(Segue::Bucket.load.playing.id).to eq("app")
    end

    it "takes such a key where a master key was wanted" do
      setup(@root, "y", "up", "s", "app", "s", "y")

      expect(Segue::Bucket.load.uploading.id).to eq("up")
    end
  end

  it "sends what it has heard so far when it's stopped" do
    allow(Segue::Covers).to receive(:new).and_raise(Interrupt)
    setup(@root, "y", "master", "master-secret", "bucket", "y")

    expect(out.string).to include("Sending what it's found so far")
    expect(out.string.scan("uploaded to").length).to eq(2)
  end
end
