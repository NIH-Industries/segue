# frozen_string_literal: true

require "securerandom"
require_relative "backblaze"
require_relative "bucket"

module Segue
  # Gets somewhere private to keep a collection, in someone's Backblaze account.
  # Either it's made for them, with a master key that's used for that and not
  # kept, or they make it themselves and give segue the two keys to it.
  class BucketMaker
    class Failure < StandardError; end

    BUCKETS = "https://secure.backblaze.com/b2_buckets.htm"
    KEYS = "https://secure.backblaze.com/app_keys.htm"

    def initialize(prompt, backblaze)
      @prompt = prompt
      @backblaze = backblaze
    end

    def make
      explain
      (@prompt.agree?("Should segue do that?", default: true) ? make_it : take_theirs).save
    end

    private

    # All that will be done to the account, before being given the key to it.
    def explain
      @prompt.say "", "Your music needs somewhere private on the internet, for the app to play it from.",
                  "In your Backblaze B2 account, segue can make:", "",
                  "  - a private bucket, with a name you choose. It keeps deleted and replaced files for 30 days",
                  "  - a key called segue-upload, that can read, write and delete files in that bucket only.",
                  "    It's kept on this computer",
                  "  - a key called segue-app, that can only read files in that bucket. It's for the app", "",
                  "That needs your master application key, which is used now and not kept. Nothing else in your",
                  "account is changed. Or say no to make them yourself, and only give segue those two keys.", ""
    end

    def make_it
      @prompt.say "", "On #{KEYS} generate a new master application key.",
                  "If something else already uses your master key, a new one will stop it working.", ""
      account = sign_in
      return take_theirs(account) unless account.runs_account?

      name, id, made = named_bucket(account)
      uploading = account.make_key("segue-upload", id, Segue::Backblaze::UPLOADING)
      playing = account.make_key("segue-app", id, Segue::Backblaze::PLAYING)
      @prompt.say "#{made ? "Made" : "Using"} #{name}, which only you can get at, and two keys to it."
      Segue::Bucket.new(name, uploading, playing, made: made)
    end

    def named_bucket(account)
      name = @prompt.ask("What should the bucket be called?", "segue-#{SecureRandom.hex(4)}")
      [name, *account.bucket(name)]
    rescue Segue::Backblaze::Failure => e
      @prompt.say "#{e.message}."
      retry if @prompt.agree?("Try another name?", default: true)
      raise
    end

    # A bucket and keys made by hand, each checked for being what was asked for.
    def take_theirs(account = nil)
      steps unless account
      account = checked(account) { |given| problem_uploading(given) }
      name = account.only_bucket
      @prompt.say "That can upload to #{name}. Now the Read Only key, for the app.", ""
      playing = checked { |given| problem_playing(given, name) }
      Segue::Bucket.new(name, account.key, playing.key)
    end

    def steps
      @prompt.say "", "1. On #{BUCKETS} create a bucket, and choose Private for the files in it.",
                  "2. On #{KEYS} add two application keys, both allowed access to only that bucket:",
                  "   one with Read and Write access for this computer, and one with Read Only access for the app.", "",
                  "First, the Read and Write key.", ""
    end

    # Asks until there's a key with nothing wrong with it.
    def checked(account = nil)
      loop do
        account ||= sign_in
        problem = yield account
        return account unless problem

        @prompt.say "#{problem}."
        raise Failure, "nothing was changed" unless @prompt.agree?("Try another key?", default: true)

        account = nil
      end
    end

    def problem_uploading(account)
      return "That key isn't limited to one bucket" unless account.only_bucket
      return "That key can't upload, so it needs Read and Write access" unless account.uploads?

      account.bucket(account.only_bucket)
      nil
    rescue Segue::Backblaze::Failure => e
      e.message
    end

    def problem_playing(account, name)
      return "That key isn't limited to #{name}" unless account.only_bucket == name
      return "That key can change your music, so it's not one to put on a phone" if account.writes?

      "That key can't read files" unless account.plays?
    end

    def sign_in
      @backblaze.call(Segue::Backblaze::Key.new(@prompt.ask("Key ID?"), @prompt.secret("Application key?")))
    rescue Segue::Backblaze::Failure => e
      @prompt.say "#{e.message}."
      retry if @prompt.agree?("Try again?", default: true)
      raise
    end
  end
end
