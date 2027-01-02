# frozen_string_literal: true

require "socket"

RSpec.describe Segue::Reach, :sandboxed do
  around do |example|
    Dir.mktmpdir("segue-reach") { |dir| @root = dir and example.run }
  end

  after { @server&.close }

  # Answers each path with a status, and then hangs up.
  def serve(statuses)
    @server = TCPServer.new("127.0.0.1", 0)
    Thread.new do
      while (client = @server.accept)
        path = client.gets.split[1]
        nil until client.gets.strip.empty?
        client.write "HTTP/1.1 #{statuses.fetch(path)} x\r\nContent-Length: 900000000\r\n\r\nmusic"
        client.close
      end
    rescue IOError, SystemCallError
      nil
    end
    Segue::Preferences.new[:remote] = "http://127.0.0.1:#{@server.addr[1]}"
  end

  def library_track(path = File.join(@root, "collection/one.mp3"))
    { key: "one.mp3", path: path }
  end

  it "tells a file that's here from one that's missing" do
    expect(described_class.of({ path: __FILE__ })).to eq(:here)
    expect(described_class.of({ path: "/nope/gone.mp3" })).to eq(:missing)
  end

  it "knows a drive that isn't plugged in, whether or not the track is in the library" do
    path = "/Volumes/segue-no-such-drive/music/one.mp3"

    expect(described_class.of({ path: path })).to eq(:away)
    expect(described_class.of(library_track(path))).to eq(:away)
    expect(described_class.place({ path: path })).to eq("/Volumes/segue-no-such-drive")
  end

  it "knows a collection that has gone, or been left empty, from one missing track" do
    collection = File.join(@root, "collection")
    Segue::Library.new.root = collection
    expect(described_class.of(library_track)).to eq(:away)

    FileUtils.mkdir(collection)
    expect(described_class.of(library_track)).to eq(:away)

    FileUtils.touch(File.join(collection, "two.mp3"))
    expect(described_class.of(library_track)).to eq(:missing)
  end

  {
    "here" => [{ "/one.mp3" => 206 }, :here],
    "here, from a server that can't send part of it" => [{ "/one.mp3" => 200 }, :here],
    "missing" => [{ "/one.mp3" => 404, "/" => 200 }, :missing],
    "missing, where nobody may list what there is" => [{ "/one.mp3" => 404, "/" => 403 }, :missing],
    "missing, when only it is broken" => [{ "/one.mp3" => 500, "/" => 200 }, :missing],
    "away, when what's behind the server is" => [{ "/one.mp3" => 500, "/" => 500 }, :away],
    "away, when it wants a password" => [{ "/one.mp3" => 401, "/" => 401 }, :away]
  }.each do |description, (statuses, verdict)|
    it "finds a remote track #{description}" do
      serve(statuses)

      expect(described_class.of(library_track)).to eq(verdict)
    end
  end

  it "knows a server that isn't running" do
    serve({})
    @server.close

    expect(described_class.of(library_track)).to eq(:away)
    expect(described_class.place(library_track)).to match(/\A127.0.0.1:\d+\z/)
  end
end
