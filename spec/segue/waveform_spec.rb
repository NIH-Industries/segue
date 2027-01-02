# frozen_string_literal: true

RSpec.describe Segue::Waveform do
  silent = -Float::INFINITY

  def levels(*runs)
    runs.flat_map { |seconds, level| [level] * (seconds * 10).round }
        .each_with_index.map { |level, index| [(index / 10.0).round(1), level] }
  end

  it "has a byte for each slice, from silence to full scale" do
    waveform = described_class.from(levels([40, silent], [40, 0.0]))

    expect(waveform.shape).to eq(([0] * 200) + ([255] * 200))
    expect(waveform.seconds).to be_within(0.01).of(80)
  end

  it "stretches a track with fewer windows than slices" do
    expect(described_class.from(levels([1, silent], [1, 0.0])).shape).to eq(([0] * 200) + ([255] * 200))
  end

  it "has nothing to show for a track that couldn't be read" do
    expect(described_class.from([])).to be_nil
  end

  it "draws the loudest column full height, and half the amplitude half as tall" do
    heights = described_class.from(levels([40, -12.04], [40, -6.02])).heights(4)

    expect(heights).to match([be_within(0.02).of(0.5), be_within(0.02).of(0.5), 1.0, 1.0])
  end

  it "draws more columns than there are slices" do
    expect(described_class.from(levels([40, silent], [40, -6])).heights(1000)).to eq(([0.0] * 500) + ([1.0] * 500))
  end

  it "draws silence flat" do
    expect(described_class.from(levels([40, silent])).heights(3)).to eq([0.0, 0.0, 0.0])
  end
end
