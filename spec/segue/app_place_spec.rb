# frozen_string_literal: true

require "socket"
require "stringio"

# Real servers, where rclone has them.
RSpec.describe Segue::AppPlace, :sandboxed do
  let(:out) { StringIO.new }

  around do |example|
    Dir.mktmpdir("segue-place") do |dir|
      @music = File.join(dir, "music")
      FileUtils.mkdir_p File.join(@music, ".segue")
      File.write(File.join(@music, ".segue/manifest.json"), "{}")
      example.run
    end
  end

  after { @servers&.each { |pid| Process.kill("TERM", pid) && Process.wait(pid) } }

  def serve(kind, *)
    port = TCPServer.open("127.0.0.1", 0) { |server| server.addr[1] }
    (@servers ||= []) << spawn("rclone", "serve", kind, File.dirname(@music), "--addr", "127.0.0.1:#{port}", *,
                               %i[out err] => File::NULL)
    100.times do
      TCPSocket.new("127.0.0.1", port).close
      break
    rescue Errno::ECONNREFUSED
      sleep 0.05
    end
    "http://127.0.0.1:#{port}"
  end

  def place(*answers, remote: "/music")
    prompt = Segue::Prompt.new(input: StringIO.new(answers.map { |line| "#{line}\n" }.join), out: out)
    described_class.new(prompt, remote)
  end

  # What rclone says it knows of a remote.
  def known(shown)
    allow(Open3).to receive(:capture2).with("rclone", "config", "show", "there", err: File::NULL)
                                      .and_return([shown, nil])
  end

  it "is for anywhere but Backblaze, and a name that rclone doesn't know" do
    expect(place).to be_elsewhere
    expect(place(remote: nil)).not_to be_elsewhere
    { "sftp" => true, "s3" => true, "b2" => false }.each do |type, elsewhere|
      known("[there]\ntype = #{type}\n")
      expect(place(remote: "there:music").elsewhere?).to be(elsewhere)
    end
    known("")
    expect(place(remote: "there:music")).not_to be_elsewhere
  end

  context "with a web address" do
    let!(:address) { serve("http", "--user", "me", "--pass", "a b&c") }

    it "asks again until the name and password work, and keeps them to itself" do
      source = place("1", "#{address}/music/", "y", "me", "wrong", "y", "#{address}/music/", "y", "me", "a b&c").ask

      expect(out.string).to include("didn't accept that name and password")
      expect(source.link).to eq("segue://source?kind=web&address=#{URI.encode_uri_component(address)}%2Fmusic" \
                                "&user=me&password=a%20b%26c")
      expect(File.stat(Segue::Paths.app).mode & 0o777).to eq(0o600)
      expect(place.saved.link).to eq(source.link)
    end

    it "notices one that isn't where the music is" do
      expect(place("1", address, "y", "me", "a b&c", "n").ask).to be_nil
      expect(out.string).to include("no library there")
    end
  end

  it "wants https for anything that isn't at home, as the app does" do
    place("1", "http://oldpc.tail1234.ts.net", "n", "n").ask

    expect(out.string).to include("has to be https")
  end

  it "asks again when the music goes somewhere else" do
    place("3").ask

    expect(place).to be_asked
    expect(place.saved).to be_nil
    expect(place(remote: "/elsewhere")).not_to be_asked
  end

  context "with S3" do
    before do
      # An older one shows its help for serve instead, and says that went well.
      help, = Open3.capture2e("rclone", "serve", "s3", "--help")
      skip "this rclone can't be an S3 server" unless help.include?("--auth-key")
    end

    it "takes what rclone knows already, and a key that can only read" do
      address = serve("s3", "--auth-key", "PLAYINGKEY,se/cret+12345", "--read-only")
      known("[there]\ntype = s3\nprovider = Minio\nendpoint = #{address}\nsecret_access_key = for-uploading\n")
      source = place("", "", "", "", "PLAYINGKEY", "se/cret+12345", remote: "there:music").ask

      expect(source.values).to eq(server: address, region: "us-east-1", bucket: "music", id: "PLAYINGKEY",
                                  key: "se/cret+12345")
      expect(source.link).to include("kind=s3&server=http%3A%2F%2F",
                                     "&region=us-east-1&bucket=music&id=PLAYINGKEY&key=se%2Fcret%2B12345")
      expect(out.string).not_to match(%r{for-uploading|se/cret})
    end

    it "won't have a key that can change things, and leaves nothing behind from finding out" do
      address = serve("s3", "--auth-key", "PLAYINGKEY,secretsecret")

      expect(place("2", address, "", "music", "PLAYINGKEY", "secretsecret", "n").ask).to be_nil
      expect(out.string).to include("can change your music")
      expect(Dir.children(File.join(@music, ".segue"))).to eq(["manifest.json"])
    end

    it "says why a key didn't work" do
      address = serve("s3", "--auth-key", "PLAYINGKEY,secretsecret")
      place("2", address, "", "music", "PLAYINGKEY", "wrong", "n").ask

      expect(out.string).to match(/That didn't work: SignatureDoesNotMatch/)
    end
  end
end
