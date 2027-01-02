# frozen_string_literal: true

require_relative "app_guide"
require_relative "app_place"
require_relative "backblaze"
require_relative "bucket"
require_relative "preferences"
require_relative "prompt"
require_relative "sign_in"

module Segue
  # segue setup key: another read-only key for the app, and the code for it. For
  # another device, or in place of a key that was deleted because one was lost.
  #
  # Any private bucket will do, whether or not setup made it, and nothing in it
  # is touched. The master key it takes is used for this and not kept.
  #
  # A collection kept anywhere else has its own ways of making keys, so for that
  # it asks for one and shows the code.
  class AppKey
    include Segue::SignIn

    class Failure < StandardError; end

    PREFIX = "segue-"

    def initialize(input: $stdin, out: $stdout, backblaze: Segue::Backblaze.method(:new))
      @prompt = Segue::Prompt.new(input: input, out: out)
      @out = out
      @backblaze = backblaze
    end

    def run
      place = Segue::AppPlace.new(@prompt, Segue::Preferences.new[:publish])
      return elsewhere(place) if place.elsewhere?

      explain
      name, key = @prompt.agree?("Should segue make one?", default: true) ? make : theirs
      remember(name, key)
      Segue::AppGuide.new(@prompt, @out).explain(Segue::Bucket.new(name, nil, key))
    end

    private

    def elsewhere(place)
      source = place.ask or return @prompt.say("", Segue::AppGuide::LATER)
      Segue::AppGuide.new(@prompt, @out).show(source)
    end

    def explain
      @prompt.say "This makes another key for the app, that can only read files in the bucket you choose, and shows",
                  "the code for it. Your music and the keys you already have are left alone.", "",
                  "It needs your master application key, which is used now and not kept. Or say no to make a Read Only",
                  "key for the bucket yourself, and segue will only be given that.", ""
    end

    def make
      account = ask_for_master
      return theirs(account) unless account.runs_account?

      bucket = choose(account.private_buckets)
      name = PREFIX + device
      key = account.make_key(name, bucket["bucketId"], Segue::Backblaze::PLAYING)
      @prompt.say "Made a key called #{name}. If you lose the device, delete that key on Backblaze's site."
      [bucket["bucketName"], key]
    end

    def choose(buckets)
      raise Failure, "there are no private buckets in that account" if buckets.empty?

      names = buckets.map { |bucket| bucket["bucketName"] }
      @prompt.say "", "Which bucket is your music in?"
      buckets[@prompt.choose(names, default: names.index(current))]
    end

    # Where music already goes, by way of setup or an rclone remote.
    def current
      Segue::Preferences.new[:publish].to_s[%r{\A[^:]+:([^/]+)}, 1]
    end

    # As much of what's typed as Backblaze allows in a name.
    def device
      typed = @prompt.ask("What device is it for?", "app")
      name = typed.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-+|-+\z/, "")[0, 80]
      name.empty? ? "app" : name
    end

    def theirs(account = nil)
      unless account
        @prompt.say "", "On #{KEYS_PAGE} add a key with Read Only access to only the bucket your music is in.",
                    ""
      end
      account = checked(account) { |given| problem_playing(given) }
      [account.only_bucket, account.key]
    end

    # So that running setup again shows one that works.
    def remember(name, key)
      saved = Segue::Bucket.load
      Segue::Bucket.new(name, saved.uploading, key, made: saved.made?).save if saved&.name == name
    end
  end
end
