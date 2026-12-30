# frozen_string_literal: true

RSpec.describe Segue::Bucket, :sandboxed do
  let(:key) { Segue::Backblaze::Key.new("id", "secret") }

  it "leaves rclone to its own config when there isn't one" do
    expect(described_class.environment).to eq({})
  end

  it "tells rclone how to reach the one that was saved" do
    described_class.new("music", key, key).save

    expect(described_class.load.remote).to eq("segueb2:music")
    listed, = Open3.capture2(described_class.environment, "rclone", "config", "show", "segueb2:", err: File::NULL)
    expect(described_class.environment).to include("RCLONE_CONFIG_SEGUEB2_ACCOUNT" => "id",
                                                   "RCLONE_CONFIG_SEGUEB2_KEY" => "secret")
    expect(listed).not_to include("couldn't find")
  end

  it "says what went wrong when Backblaze does" do
    refusing = ->(*) { [401, { code: "unauthorized" }.to_json] }
    expect do
      Segue::Backblaze.new(key, transport: refusing)
    end.to raise_error(Segue::Backblaze::Failure, /didn't accept that key/)

    broken = ->(*) { [502, "<html>"] }
    expect do
      Segue::Backblaze.new(key, transport: broken)
    end.to raise_error(Segue::Backblaze::Failure, /isn't making sense/)
  end
end
