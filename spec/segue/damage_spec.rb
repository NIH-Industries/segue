# frozen_string_literal: true

RSpec.describe Segue::Damage do
  around do |example|
    Dir.mktmpdir("segue-damage") { |dir| @directory = dir and example.run }
  end

  # Something with more to it than a tone, as real music has.
  def damage(extension)
    path = File.join(@directory, "track.#{extension}")
    system("ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "anoisesrc=d=8:c=pink:seed=1", path, exception: true)
    File.binwrite(path, yield(File.binread(path))) if block_given?
    Segue::Analysis.listen(path)[:damage]
  end

  %w[mp3 flac m4a].each do |extension|
    it "finds nothing wrong with a sound #{extension}" do
      expect(damage(extension)).to be_nil
    end

    it "notices when a #{extension} has been cut short, blanked in the middle or emptied" do
      expect(damage(extension) { |data| data[0, data.length / 2] }).to match(/stops at|can't be read/)
      expect(damage(extension) do |data|
        data.tap do
          data[data.length / 2, 16_384] = "\0" * 16_384
        end
      end).to match(/stops at|can't be read/)
      expect(damage(extension) { "" }).to eq("can't be read")
    end
  end

  it "doesn't hold a track to a length that was only guessed at" do
    log = "[mp3 @ 0x1] [warning] Estimating duration from bitrate, this may be inaccurate\n  Duration: 00:04:00.00,"

    expect(described_class.found(log, 100.0)).to be_nil
    expect(described_class.found(log.lines.last, 100.0)).to eq("stops at 01:40 of 04:00")
  end
end
