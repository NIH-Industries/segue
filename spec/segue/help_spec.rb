# frozen_string_literal: true

RSpec.describe Segue::Help do
  let(:executable) { File.read(File.expand_path("../../exe/segue", __dir__)) }
  # The first spelling of each, as the rest are aliases
  let(:commands) { executable.scan(/^when "([a-z]+)"/).flatten }

  it "covers every command" do
    expect(commands).not_to be_empty
    expect(commands.reject { |command| described_class::TEXT.match?(/^ *#{command}\b[^:\n]*: /) }).to eq([])
  end

  it "only has commands that exist" do
    listed = described_class::TEXT.scan(/^ *([a-z]+)\b[^:\n]*: /).flatten.uniq
    expect(listed - commands).to eq(["help"])
  end
end
