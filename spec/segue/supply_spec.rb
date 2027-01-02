# frozen_string_literal: true

RSpec.describe Segue::Supply, :sandboxed do
  subject(:supply) { described_class.new(clock: -> { now.first }, log: ->(message) { log << message }) }

  let(:now) { [100.0] }
  let(:log) { [] }
  let(:verdicts) { Hash.new(:here) }

  before do
    allow(Segue::Reach).to receive(:of) { |track| verdicts[track[:title]] }
    allow(Segue::Reach).to receive(:place).and_return("localhost:8080")
    %w[one two three].each do |title|
      Segue::Queue.enqueue(title: title, key: "#{title}.mp3", path: "/nope/#{title}.mp3")
    end
  end

  def queued
    Segue::Queue.entries.map { |entry| YAML.load_file(entry)[:title] }
  end

  # Once to start looking, and again when it has.
  def look
    supply.next
    supply.instance_variable_get(:@look)&.join
    supply.next
  end

  it "keeps every track while the music is away, and says so once" do
    verdicts.default = :away
    50.times { supply.next }

    expect(queued).to eq(%w[one two three])
    expect(supply.notice).to eq("can't reach localhost:8080 - keeping the queue until it's back")
    expect(log.length).to eq(1)
    expect(Segue::Reach).to have_received(:of).once
  end

  it "carries on by itself once it's back" do
    verdicts.default = :away
    supply.next
    verdicts.default = :here
    expect(look).to be_nil

    now[0] += described_class::RETRY_SECONDS
    expect(look).to include(title: "one")
    expect(supply).to have_attributes(notice: nil, away?: false)
    expect(log.last).to include("reached again")
  end

  it "looks again at once when asked to play" do
    verdicts.default = :away
    supply.next
    verdicts.default = :here
    supply.hurry

    expect(look).to include(title: "one")
  end

  it "goes on waiting when it's still away" do
    verdicts.default = :away
    supply.next
    now[0] += described_class::RETRY_SECONDS

    expect(look).to be_nil
    expect(supply).to be_away
    expect(log.length).to eq(1)
  end

  it "steps over one that's missing, and says which" do
    verdicts["one"] = :missing

    expect(supply.next).to include(title: "two")
    expect(log).to eq(["skipped /nope/one.mp3, which isn't there"])
    expect(supply.notice).to be_nil
  end

  it "has nothing to wait for once the queue is cleared" do
    verdicts.default = :away
    supply.next
    Segue::Queue.clear
    now[0] += described_class::RETRY_SECONDS
    supply.next

    expect(supply).to have_attributes(notice: nil, away?: false)
  end

  it "plays from the drive when the server is away and the collection is here" do
    Segue::Preferences.new[:remote] = "http://localhost:8080"
    Segue::Queue.clear
    Segue::Queue.enqueue(title: "here", key: "here.mp3", path: __FILE__)
    verdicts.default = :away
    track = supply.next

    expect(Segue::Source.location(track)).to eq(__FILE__)
    expect(supply.notice).to eq("can't reach localhost:8080 - playing from the drive")
    Segue::Queue.requeue([track])
    expect(Segue::Queue.peek).not_to include(:local)
  end
end
