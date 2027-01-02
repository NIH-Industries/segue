# frozen_string_literal: true

require "open3"
require_relative "app_source"
require_relative "bucket_maker"
require_relative "code"
require_relative "preferences"
require_relative "sign_in"

module Segue
  # Gets the app playing from a bucket: a code for a phone's camera, a link for
  # this Mac, and what to type in for anything else.
  class AppGuide
    APP = "/Applications/Segue.app"
    LATER = "Once the app can get at your music, segue setup key shows a code to scan for it."

    def initialize(prompt, out, app: APP)
      @prompt = prompt
      @out = out
      @app = app
    end

    def explain(bucket)
      return show(Segue::AppSource.backblaze(bucket.playing)) if bucket.playing

      @prompt.say "", "Your music is ready to play."
      by_hand(bucket)
    end

    def show(source)
      @prompt.say "", "Your music is ready to play."
      code = Segue::Code.new(source)
      draw(code) if code.fits?(@out)
      @prompt.say "To type it in instead, change the source to #{source.title} in the app's settings and enter:", "",
                  *table(source.fields), "", *warning(source)
      offer(source, code)
    end

    private

    def by_hand(bucket)
      @prompt.say "In the app's settings, change the source to Backblaze B2 and enter",
                  "a read-only key for #{bucket.name}, which you can make on #{Segue::SignIn::KEYS_PAGE}"
    end

    def table(fields)
      width = fields.keys.map(&:length).max
      fields.map { |label, value| "  #{label.ljust(width)}  #{value}" }
    end

    def warning(source)
      return ["Anyone who finds that address could listen too, so have it ask for a password."] if source.fields.one?

      ["Don't share it or keep a picture of it, as anyone with it could listen too.",
       *("It can play your music but not change it." unless source.kind == "web")]
    end

    def draw(code)
      @prompt.say "Install Segue on your phone or iPad, then point its camera at this:", "", *code.lines, ""
    end

    # Once for each key, as it stays set up after that. The link is handed over
    # where it won't be in a list of what's running.
    def offer(source, code)
      preferences = Segue::Preferences.new
      return if preferences[:offered] == source.id || !File.directory?(@app)

      preferences[:offered] = source.id
      return unless @prompt.agree?("Play it in Segue on this Mac too?", default: true)

      _, opened = Open3.capture2e("osascript", "-", stdin_data: "open location \"#{code.link}\"\n")
      @prompt.say opened.success? ? "Segue is asking about it now." : "Segue didn't open, so type it in instead."
    end
  end
end
