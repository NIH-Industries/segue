# frozen_string_literal: true

RSpec.describe Segue::WaveformStrip do
  def state(shape, **more)
    { track: { title: "Roads" }, position: 0, marks: {}, waveform: { seconds: 100.0, shape: shape } }.merge(more)
  end

  def rows(state, width)
    described_class.lines(state, width).map(&:last).join.split("\n")
  end

  # The colour of each column of the bottom row.
  def colours(state, width)
    row = described_class.lines(state, width).slice_after { |_, text| text == "\n" }.to_a[1][0..-2]
    row.flat_map { |colour, text| [colour] * text.length }
  end

  it "draws loud parts over both rows and leaves silence empty" do
    expect(rows(state(([255] * 200) + ([0] * 200)), 4)).to eq(["██  ", "██  "])
  end

  it "picks out what has played, where it's got to and what is to come" do
    expect(colours(state([255] * 400, position: 50), 5)).to eq([2, 2, 11, 7, 7])
  end

  it "makes what the cue points leave out faint" do
    marks = { cue_in: 10, gap: 40, resume: 60, cue_out: 90 }

    expect(colours(state([255] * 400, position: 12, marks: marks), 10)).to eq([8, 11, 7, 7, 8, 8, 7, 7, 7, 8])
  end

  it "draws nothing with nothing playing, or a track not listened to" do
    expect(described_class.lines(state([255] * 400, track: nil), 10)).to eq([])
    expect(described_class.lines(state([255] * 400, waveform: nil), 10)).to eq([])
  end
end
