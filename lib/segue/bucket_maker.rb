# frozen_string_literal: true

require "securerandom"
require_relative "backblaze"
require_relative "bucket"

module Segue
  # Makes somewhere private to keep a collection, given a key to a Backblaze
  # account, which is used for that and not kept.
  class BucketMaker
    class Failure < StandardError; end

    KEYS = "https://secure.backblaze.com/app_keys.htm"

    def initialize(prompt, backblaze)
      @prompt = prompt
      @backblaze = backblaze
    end

    def make
      @prompt.say "", "Your music needs somewhere private on the internet, for the app to play it from.",
                  "This makes a private bucket for it in your Backblaze B2 account.", "",
                  "On #{KEYS} is your master application key. Generate a new one and paste it here.",
                  "It's used now to make the bucket and two lesser keys, and isn't kept.",
                  "(If something else already uses your master key, a new one will stop it working.)", ""
      account = @backblaze.call(Segue::Backblaze::Key.new(@prompt.ask("Key ID?"), @prompt.secret("Application key?")))
      (account.runs_account? ? new_bucket(account) : given_bucket(account)).save
    end

    private

    def new_bucket(account)
      name, id = named_bucket(account)
      uploading = account.make_key("segue-upload", id, Segue::Backblaze::UPLOADING)
      playing = account.make_key("segue-app", id, Segue::Backblaze::PLAYING)
      @prompt.say "Made #{name}, which only you can get at."
      Segue::Bucket.new(name, uploading, playing)
    end

    def named_bucket(account)
      name = @prompt.ask("What should the bucket be called?", "segue-#{SecureRandom.hex(4)}")
      [name, account.bucket(name)]
    rescue Segue::Backblaze::Failure => e
      @prompt.say "#{e.message}."
      retry if @prompt.agree?("Try another name?", default: true)
      raise
    end

    # A key for one bucket that was made by hand, which can't make another.
    def given_bucket(account)
      name = account.only_bucket
      unless name && account.uploads?
        raise Failure, "that key can't make a bucket - use the master key, or one that can read and write one bucket"
      end

      account.bucket(name)
      Segue::Bucket.new(name, account.key)
    end
  end
end
