# frozen_string_literal: true

module Segue
  # Jumping the long silence a hidden track hides behind, for the controller
  # that includes it.
  module Gaps
    private

    # Only once a track, since mpv can go on reporting the old position for a
    # moment after a jump.
    def skip_gap
      return if @jumped.equal?(@track) || !(resume = @cues.resume_from(@player.position))

      @jumped = @track
      @player.seek(resume)
    end
  end
end
