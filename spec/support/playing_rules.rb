# frozen_string_literal: true

require "json"
require "segue"

# Example tracks, and what segue makes of them, for the apps that have the same
# rules in another language to test against. `rake rules` writes them out.
#
# A mark past the end of the file is left out on purpose: the apps know how long
# the file really is and stop there, where segue leaves that to mpv.
module PlayingRules
  FILE = File.expand_path("../fixtures/playing-rules.json", __dir__)
  OVERLAP = Segue::Transitions::CROSSFADE_TRIGGER_SECONDS

  # The position is where the track has got to when the next one takes over.
  TRACKS = [
    { name: "no marks", length: 200, position: 195 },
    { name: "every mark", length: 200, marks: { cue_in: 2.5, segue: 186, cue_out: 192 }, position: 186 },
    { name: "skipped just before cue out", length: 200, marks: { segue: 186, cue_out: 192 }, position: 191.8 },
    { name: "only a cue in", length: 200, marks: { cue_in: 3 }, position: 195 },
    { name: "only a cue out", length: 200, marks: { cue_out: 150 }, position: 145 },
    { name: "fades out to the end of the file", length: 200, marks: { segue: 190 }, position: 190 },
    { name: "cuts at the end", length: 200, marks: { segue: 200 }, position: 200 },
    { name: "cuts just short of cue out", length: 200, marks: { segue: 179.6, cue_out: 180.4 }, position: 179.6 },
    { name: "cuts exactly a second short", length: 200, marks: { segue: 199 }, position: 199 },
    { name: "fades just over a second short", length: 200, marks: { segue: 198.5 }, position: 198.5 },
    { name: "starts the next after cue out", length: 200, marks: { segue: 180, cue_out: 150 }, position: 150 },
    { name: "starts the next before cue in", length: 200, marks: { cue_in: 10, segue: 5 }, position: 10 },
    { name: "stops before it starts", length: 200, marks: { cue_in: 100, cue_out: 50 }, position: 100 },
    { name: "silence before a hidden track", length: 200, marks: { gap: 60, resume: 160, segue: 190 }, position: 190 },
    { name: "silence past cue out", length: 200, marks: { gap: 60, resume: 160, cue_out: 150 }, position: 145 },
    { name: "silence before cue in", length: 200, marks: { cue_in: 70, gap: 60, resume: 160 }, position: 195 },
    { name: "shorter than the overlap", length: 3, position: 0 }
  ].freeze

  LEVELS = [
    { name: "loud", lufs: -8.0, peak: 0.0 },
    { name: "already on target", lufs: -16.0, peak: -1.0 },
    { name: "quiet, with room", lufs: -22.0, peak: -9.0 },
    { name: "quiet, held back by its peak", lufs: -20.0, peak: -2.5 },
    { name: "quiet, with its peak inside the headroom", lufs: -20.0, peak: -0.5 },
    { name: "quiet, with a peak at full scale", lufs: -20.0, peak: 0.0 },
    { name: "too quiet to turn all the way up", lufs: -40.0, peak: -30.0 },
    { name: "rounds a half up away from zero", lufs: -22.25, peak: -20.0 },
    { name: "rounds a half down away from zero", lufs: -9.75, peak: 0.0 },
    { name: "another target", lufs: -20.0, peak: -9.0, target: -14.0 }
  ].freeze

  module_function

  def to_json(*)
    examples = { cues: TRACKS.map { |track| cues(track) }, loudness: LEVELS.map { |level| loudness(level) } }
    "#{JSON.pretty_generate(examples)}\n"
  end

  def cues(track)
    track = { marks: {}, overlap: OVERLAP }.merge(track)
    cues = Segue::Cues.new(track[:length], track[:marks])
    track.merge(expect: placement(cues, track[:overlap]).merge(fades(cues, track[:position])))
  end

  def placement(cues, overlap)
    { start: cues.start, finish: cues.finish, length: cues.length, handover: cues.handover(overlap),
      handover_without_overlap: cues.handover(0), cut: cues.cut?, fades_out: cues.fades_out? }
  end

  # The player's own fades, unless the way the track ends calls for others.
  def fades(cues, position)
    usual = Segue::Player::FADE_SECONDS
    { fade_in: usual, fade_out: usual }.merge(Object.new.extend(Segue::Transitions).send(:ramps, cues, position))
  end

  def loudness(level)
    level = { target: Segue::Loudness::DEFAULT_TARGET }.merge(level)
    level.merge(expect: { gain: Segue::Loudness.gain(level, level[:target]) })
  end
end
