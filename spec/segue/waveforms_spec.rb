# frozen_string_literal: true

RSpec.describe Segue::Waveforms, :sandboxed do
  let(:levels) { Array.new(800) { |index| [index / 10.0, -6.0] } }

  it "gives back what it was given" do
    described_class.new.record("a.mp3", levels)

    expect(described_class.existing.find("a.mp3")).to eq(Segue::Waveform.from(levels))
  end

  it "has nothing for a track not listened to" do
    expect(described_class.new.find("a.mp3")).to be_nil
  end

  it "forgets a track that can't be read any more" do
    store = described_class.new
    store.record("a.mp3", levels)
    store.record("a.mp3", [])

    expect(store.find("a.mp3")).to be_nil
  end

  it "makes no store just by looking" do
    expect(described_class.existing).to be_nil
    expect(File.exist?(Segue::Paths.waveforms)).to be(false)
  end
end
