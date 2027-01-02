# frozen_string_literal: true

# Real rclone, with a directory for a bucket.
RSpec.describe Segue::TrackCache, :sandboxed do
  let(:track) { { key: "The xx/01 In[t]ro #1?.mp3", path: "/gone/one.mp3", size: 5 } }
  let(:log) { [] }

  around do |example|
    Dir.mktmpdir("segue-bucket") { |dir| @bucket = dir and example.run }
  end

  before { Segue::Preferences.new[:remote] = ":local:#{@bucket}" }

  def put(key, content = "music")
    File.join(@bucket, key).then { |path| FileUtils.mkdir_p(File.dirname(path)) && File.write(path, content) }
  end

  def fetch(wanted = track)
    described_class.fetch(wanted, log: ->(message) { log << message })
  end

  it "fetches a track once, and plays it from here" do
    put(track[:key])
    expect(fetch).to eq(:here)
    expect(File.read(Segue::Source.location(track))).to eq("music")

    FileUtils.rm_rf Dir.glob(File.join(@bucket, "*"))
    expect(fetch).to eq(:here)
  end

  it "fetches one again when it has been replaced" do
    put(track[:key])
    fetch

    expect(described_class.here?(track.merge(size: 6))).to be false
  end

  it "knows one that's missing from everything being gone" do
    put("other.mp3")
    expect(fetch).to eq(:missing)

    FileUtils.rm File.join(@bucket, "other.mp3")
    expect(fetch).to eq(:away)
  end

  it "takes rclone copying nothing for a missing track, as it does from a bucket" do
    done = instance_double(Process::Status, success?: true)
    allow(Open3).to receive(:capture3) { |*arguments| [arguments.include?("lsf") ? "A/\n" : "", "", done] }

    expect(fetch).to eq(:missing)
  end

  it "says why when the place can't be reached" do
    Segue::Preferences.new[:remote] = "segue-no-such-remote:music"

    expect(fetch).to eq(:away)
    expect(log.first).to include("couldn't fetch The xx/01", "segue-no-such-remote")
  end

  it "leaves nothing behind but the track" do
    put(track[:key])
    fetch
    fetch(key: "gone.mp3")

    expect(Dir.children(Segue::Paths.tracks)).to eq([File.basename(described_class.path(track))])
  end

  it "downloads once for everyone who asks at the same time" do
    put(track[:key])
    allow(Segue::Rclone).to receive(:copy).and_call_original
    verdicts = Array.new(3) { Thread.new { fetch } }.map(&:value)

    expect(verdicts).to eq(%i[here here here])
    expect(Segue::Rclone).to have_received(:copy).once
  end

  it "clears away what was played longest ago" do
    tracks = %w[one two three].map { |name| { key: "#{name}.mp3" } }
    tracks.each_with_index do |one, age|
      File.write(described_class.path(one), "12345")
      File.utime(Time.at(age), Time.at(age), described_class.path(one))
    end
    described_class.touch(tracks.first)
    described_class.sweep(10)

    expect(tracks.map { |one| described_class.here?(one) }).to eq([true, false, true])
  end
end
