# frozen_string_literal: true

RSpec.describe Segue::Source do
  let(:remote) { "http://localhost:8080" }
  let(:track) { { key: "aphex/xtal.flac", path: "/Volumes/music/aphex/xtal.flac" } }

  describe ".location" do
    it "plays from the file when nothing remote is configured" do
      expect(described_class.location(track, nil)).to eq("/Volumes/music/aphex/xtal.flac")
    end

    it "plays from the url when one is configured" do
      expect(described_class.location(track, remote)).to eq("http://localhost:8080/aphex/xtal.flac")
    end

    # queued from a path rather than found in the library, so there is no key
    # to hang off the url and nowhere else it could come from
    it "plays a track with no library key from where it sits" do
      expect(described_class.location({ path: "/tmp/demo.mp3" }, remote)).to eq("/tmp/demo.mp3")
    end

    it "does not double the separator when the url ends in one" do
      expect(described_class.location(track, "http://localhost:8080/")).to eq("http://localhost:8080/aphex/xtal.flac")
    end
  end

  describe "somewhere that rclone knows" do
    it "isn't a url, whatever else it is" do
      expect(%w[b2:music b2: :sftp,host=attic:music].map { |remote| described_class.rclone?(remote) }).to all(be true)
      expect(["http://localhost:8080", "HTTPS://example.com", "/Volumes/a:b", nil].map do |remote|
        described_class.rclone?(remote)
      end).to all(be false)
    end

    it "plays a track from what has been fetched", :sandboxed do
      expect(described_class.location(track, "b2:music")).to start_with(Segue::Paths.tracks).and(end_with(".flac"))
      expect(described_class.location({ path: "/tmp/demo.mp3" }, "b2:music")).to eq("/tmp/demo.mp3")
    end

    it "has the key as it is for rclone" do
      expect(described_class.address(track, "b2:music")).to eq("b2:music/aphex/xtal.flac")
      expect(described_class.address(track, "b2:")).to eq("b2:aphex/xtal.flac")
    end
  end

  describe ".escape" do
    it "escapes spaces" do
      expect(described_class.escape("The xx/01 Intro.mp3")).to eq("The%20xx/01%20Intro.mp3")
    end

    # a hash would start a fragment and a question mark a query, so either
    # would cut the url short of the track it names
    it "escapes the characters that would end the path early" do
      expect(described_class.escape("a#b?c&d.mp3")).to eq("a%23b%3Fc%26d.mp3")
    end

    it "keeps the separators between segments" do
      expect(described_class.escape("a/b/c.mp3")).to eq("a/b/c.mp3")
    end

    it "escapes characters outside ascii" do
      expect(described_class.escape("Björk.flac")).to eq("Bj%C3%B6rk.flac")
    end
  end

  it "plays a library track from the collection when it's been told to" do
    expect(described_class.location({ **track, local: true }, remote)).to eq(track[:path])
  end

  describe ".local?" do
    it "knows a url from a path" do
      expect(described_class.local?("/Volumes/music/a.flac")).to be true
      expect(described_class.local?("http://localhost:8080/a.flac")).to be false
      expect(described_class.local?("https://example.com/a.flac")).to be false
    end
  end
end
