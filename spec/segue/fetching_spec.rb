# frozen_string_literal: true

RSpec.describe Segue::Supply, "with tracks to fetch", :sandboxed do
  subject(:supply) { described_class.new(clock: -> { now.first }, log: ->(message) { log << message }) }

  let(:now) { [100.0] }
  let(:log) { [] }
  let(:verdicts) { Hash.new(:here) }
  let(:gate) { Thread::Queue.new }

  before do
    Segue::Preferences.new[:remote] = "b2:music"
    # Each waits to be let go, and then arrives or doesn't.
    allow(Segue::TrackCache).to receive(:fetch) do |track|
      gate.pop
      verdicts[track[:title]].tap do |verdict|
        File.write(Segue::TrackCache.path(track), "music") if verdict == :here
      end
    end
    %w[one two].each { |title| enqueue(title) }
  end

  def enqueue(title, path: "/nope/#{title}.mp3")
    Segue::Queue.enqueue(title: title, key: "#{title}.mp3", path: path)
  end

  def arrive(tracks = 1)
    tracks.times { gate << true }
    fetching = supply.instance_variable_get(:@fetching)
    fetching.instance_variable_get(:@thread).join
  end

  it "keeps a track queued until it's here, and says what it's waiting for" do
    3.times { expect(supply.next).to be_nil }
    expect(supply).to have_attributes(fetching?: true, away?: false, notice: "fetching one")
    expect(Segue::Queue.length).to eq(2)

    arrive
    expect(supply.next).to include(title: "one")
    expect(supply).to have_attributes(fetching?: false, notice: nil)
    expect(Segue::TrackCache).to have_received(:fetch).once
  end

  it "has one ready that it was told to prepare" do
    supply.prepare
    arrive

    expect(supply.next).to include(title: "one")
  end

  it "prepares whatever is next after the queue has changed" do
    supply.prepare
    Segue::Queue.swap(0, 1) { nil }
    supply.prepare
    arrive(2)

    expect(supply.next).to include(title: "two")
  end

  it "doesn't keep trying to prepare one that has just failed" do
    verdicts["one"] = :away
    supply.prepare
    arrive
    3.times { supply.prepare }
    expect(Segue::TrackCache).to have_received(:fetch).once

    now[0] += Segue::Fetching::RETRY_SECONDS
    supply.prepare
    expect(supply.next).to be_nil
    expect(supply).to be_fetching
  end

  it "steps over one that isn't in the bucket, and fetches the next" do
    verdicts["one"] = :missing
    supply.next
    arrive

    expect(supply.next).to be_nil
    expect(supply.notice).to eq("fetching two")
    expect(log).to eq(["skipped b2:music/one.mp3, which isn't there"])
  end

  it "keeps the queue when the bucket can't be reached" do
    verdicts.default = :away
    supply.next
    arrive

    expect(supply.next).to be_nil
    expect(Segue::Queue.length).to eq(2)
    expect(supply).to have_attributes(away?: true, notice: "can't reach b2:music - keeping the queue until it's back")
  end

  it "plays from the drive when the bucket can't be reached and the collection is here" do
    Segue::Queue.clear
    enqueue("here", path: __FILE__)
    verdicts.default = :away
    supply.next
    arrive

    expect(Segue::Source.location(supply.next)).to eq(__FILE__)
  end
end
