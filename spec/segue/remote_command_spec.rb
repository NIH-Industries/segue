# frozen_string_literal: true

RSpec.describe Segue::RemoteCommand, :sandboxed do
  def remote = Segue::Preferences.new[:remote]

  it "remembers a bucket that there's something in, and forgets it again" do
    Dir.mktmpdir("segue-bucket") do |bucket|
      FileUtils.touch File.join(bucket, "one.mp3")
      expect { described_class.call(":local:#{bucket}") }.to output(/playing the library from :local:/).to_stdout
      expect(remote).to eq(":local:#{bucket}")
    end
    expect { described_class.call("off") }.to output(/from local files/).to_stdout
    expect(remote).to be_nil
  end

  it "won't change to one that's empty, or that rclone doesn't know" do
    Segue::Preferences.new[:remote] = "http://localhost:8080"
    Dir.mktmpdir("segue-bucket") do |bucket|
      expect { described_class.call(":local:#{bucket}") }.to raise_error(SystemExit).and output(/nothing in/).to_stderr
    end
    expect { described_class.call("segue-no-such-remote:x") }
      .to raise_error(SystemExit).and output(/can't play from/).to_stderr
    expect(remote).to eq("http://localhost:8080")
  end

  it "says which it is without changing it" do
    Segue::Preferences.new[:remote] = "http://localhost:8080"

    expect { described_class.call(nil) }.to output(/localhost/).to_stdout
    expect(remote).to eq("http://localhost:8080")
  end
end
