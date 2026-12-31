# frozen_string_literal: true

require_relative "backblaze"
require_relative "bucket"
require_relative "bucket_maker"
require_relative "pool"
require_relative "preferences"
require_relative "prompt"

module Segue
  # segue setup undo: empties the bucket that setup made, so that Backblaze will
  # let it be deleted, and forgets the keys to it. The music here is left alone.
  #
  # Only ever a bucket that setup made for itself, and only once its name has
  # been typed out, as nothing in it can be got back.
  class Undo
    class Failure < StandardError; end

    WORKERS = 8
    PROGRESS = 500

    def initialize(input: $stdin, out: $stdout, backblaze: Segue::Backblaze.method(:new))
      @prompt = Segue::Prompt.new(input: input, out: out)
      @backblaze = backblaze
    end

    def run
      bucket = Segue::Bucket.load or raise Failure, "segue setup hasn't made a bucket, so there's nothing to undo"
      return not_ours(bucket) unless bucket.made?

      account = sign_in(bucket) or return
      empty(account, bucket)
      forget(bucket)
      @prompt.say "", "#{bucket.name} is empty, and segue has forgotten it. Your music here hasn't been touched.",
                  "To finish, delete the bucket on #{Segue::BucketMaker::BUCKETS}",
                  "and the segue-upload and segue-app keys on #{Segue::SignIn::KEYS_PAGE}"
    end

    private

    # One that wasn't made by setup could have anything in it.
    def not_ours(bucket)
      @prompt.say "segue setup didn't make #{bucket.name}, so it won't empty it."
      offer_to_forget(bucket)
    end

    def offer_to_forget(bucket)
      forgotten = @prompt.agree?("Forget it on this computer?", default: false)
      forget(bucket) if forgotten
      @prompt.say(forgotten ? "Forgotten." : "Nothing was changed.")
    end

    # The key or the bucket may have been deleted already, which leaves only
    # what's remembered here.
    def sign_in(bucket)
      @backblaze.call(bucket.uploading)
    rescue Segue::Backblaze::Failure => e
      @prompt.say "Couldn't get at #{bucket.name}: #{e.message}.",
                  "Nothing in it was deleted, so if the bucket is still there, so are its files."
      offer_to_forget(bucket)
      nil
    end

    def empty(account, bucket)
      versions = account.versions
      return if versions.empty?

      @prompt.say "This deletes everything in #{bucket.name} for good, and what Backblaze keeps of deleted files:",
                  "#{versions.length} files, #{(versions.sum { |file| file["contentLength"].to_i } / 1e6).ceil} MB.",
                  "If it's your only other copy of your music, think twice."
      unless @prompt.ask("Type the bucket's name to go ahead, or anything else to stop:") == bucket.name
        raise Failure, "nothing was changed"
      end

      delete(account, versions)
      left = account.versions.length
      raise Failure, "#{left} files couldn't be deleted - run segue setup undo again" if left.positive?
    end

    # One that has gone already is no trouble, and any other is counted at the end.
    def delete(account, versions)
      done = 0
      Segue::Pool.each(versions, workers: WORKERS, work: account.method(:delete)) do
        done += 1
        @prompt.say "#{done}/#{versions.length} deleted" if (done % PROGRESS).zero?
      end
    end

    def forget(bucket)
      preferences = Segue::Preferences.new
      preferences[:publish] = nil if preferences[:publish] == bucket.remote
      preferences[:setup] = nil
      Segue::Bucket.forget
    end
  end
end
