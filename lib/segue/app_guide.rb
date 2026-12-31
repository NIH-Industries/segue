# frozen_string_literal: true

require "open3"
require_relative "bucket_maker"
require_relative "code"
require_relative "preferences"
require_relative "sign_in"

module Segue
  # Gets the app playing from a bucket: a code for a phone's camera, a link for
  # this Mac, and the key itself for anything else.
  class AppGuide
    APP = "/Applications/Segue.app"

    def initialize(prompt, out, app: APP)
      @prompt = prompt
      @out = out
      @app = app
    end

    def explain(bucket)
      key = bucket.playing
      @prompt.say "", "Your music is ready to play."
      return by_hand(bucket) unless key

      code = Segue::Code.new(key)
      show(code) if code.fits?(@out)
      @prompt.say "To type it in instead, change the source to Backblaze B2 in the app's settings and enter:", "",
                  "  Key ID           #{key.id}", "  Application key  #{key.secret}", "",
                  "It can play your music but not change it. Don't share it or keep a picture of it, as anyone",
                  "with it could listen too."
      offer(key, code)
    end

    private

    def by_hand(bucket)
      @prompt.say "In the app's settings, change the source to Backblaze B2 and enter",
                  "a read-only key for #{bucket.name}, which you can make on #{Segue::SignIn::KEYS_PAGE}"
    end

    def show(code)
      @prompt.say "Install Segue on your phone or iPad, then point its camera at this:", "", *code.lines, ""
    end

    # Once for each key, as it stays set up after that. The link is handed over
    # where it won't be in a list of what's running.
    def offer(key, code)
      preferences = Segue::Preferences.new
      return if preferences[:offered] == key.id || !File.directory?(@app)

      preferences[:offered] = key.id
      return unless @prompt.agree?("Play it in Segue on this Mac too?", default: true)

      _, opened = Open3.capture2e("osascript", "-", stdin_data: "open location \"#{code.link}\"\n")
      @prompt.say opened.success? ? "Segue is asking about it now." : "Segue didn't open, so type the key in instead."
    end
  end
end
