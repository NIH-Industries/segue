# frozen_string_literal: true

require "stringio"

RSpec.describe Segue::AppGuide, :sandboxed do
  let(:key) { Segue::Backblaze::Key.new("005abc", "K005/a+b") }
  let(:bucket) { Segue::Bucket.new("music", Segue::Backblaze::Key.new("up", "up-secret"), key) }
  let(:code) { Segue::Code.new(Segue::AppSource.backblaze(key)) }
  let(:out) { StringIO.new }

  def explain(answers = "", app: "/nowhere")
    described_class.new(Segue::Prompt.new(input: StringIO.new(answers), out: out), out, app: app).explain(bucket)
  end

  # A terminal of this many rows and columns.
  def terminal(*size)
    allow(out).to receive_messages(tty?: true, winsize: size)
  end

  it "makes a link of the key that only plays" do
    expect(code.link).to eq("segue://source?kind=backblaze&id=005abc&key=K005%2Fa%2Bb")
  end

  it "draws every square of the code, two to a character" do
    drawn = code.lines.flat_map do |line|
      pairs = line.scan(/38;5;(\d+);48;5;(\d+)m/)
      [pairs.map { |upper, _| upper == "16" }, pairs.map { |_, lower| lower == "16" }]
    end

    expect(drawn.first(code.squares.length)).to eq(code.squares)
  end

  it "shows the code where there's room for it, and the key either way" do
    terminal(60, 100)
    explain
    expect(out.string).to include(code.lines.first, "K005/a+b")
    expect(out.string).not_to include("up-secret")

    out.truncate(0)
    terminal(60, 30)
    explain
    expect(out.string).to include("K005/a+b")
    expect(out.string).not_to include("▀")
  end

  it "offers to open the app on this Mac, only the once" do
    given = []
    allow(Open3).to receive(:capture2e) { |*command, **options|
      given.push([command, options]) && ["", double(success?: true)]
    }
    explain("y\n", app: Dir.tmpdir)
    explain("", app: Dir.tmpdir)

    expect(given.length).to eq(1)
    expect(given.first.first.join).not_to include("K005")
    expect(given.first.last[:stdin_data]).to include(code.link)
  end
end
