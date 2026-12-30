# frozen_string_literal: true

require "stringio"

RSpec.describe Segue::Listening, :sandboxed do
  let(:out) { StringIO.new }
  let(:library) { Segue::Library.new }
  let(:root) { File.join(ENV.fetch("SEGUE_HOME"), "music").tap { |dir| FileUtils.mkdir_p(dir) } }

  before do
    library.root = root
    5.times do |number|
      path = File.join(root, "#{number}.mp3")
      system("ffmpeg", "-v", "error", "-f", "lavfi", "-i", "sine=duration=2", path, exception: true)
      library.upsert(key: "#{number}.mp3", title: "a", artist: "a", album: "b", albumartist: nil, length: 2,
                     number: nil, date: nil, size: 1, mtime: 1, generation: 1)
    end
  end

  def listen(sample, answers = "")
    described_class.new(library, Segue::Prompt.new(input: StringIO.new(answers), out: out), out: out,
                                                                                            sample: sample).run
  end

  def left
    library.unanalysed(Segue::Analyser::VERSION).length
  end

  it "gets on with it when there are only a few" do
    listen(5)

    expect(left).to eq(0)
    expect(out.string).not_to include("Start now?")
  end

  it "listens to some, and says how long the rest should take before asking" do
    listen(2, "n\n")

    expect(left).to eq(3)
    expect(out.string).to include("There are 3 more to listen to, which should take a minute or so.")
    listen(2, "y\n")
    expect(left).to eq(0)
  end

  it "is only as exact about the time as it can be" do
    expect([20, 200, 1300, 9000].map { |seconds| described_class.roughly(seconds) })
      .to eq(["a minute or so", "about 4 minutes", "about 25 minutes", "about 3 hours"])
  end
end
