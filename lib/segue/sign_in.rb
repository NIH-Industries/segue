# frozen_string_literal: true

require_relative "backblaze"

module Segue
  # Asking for a Backblaze key, and again when there's something wrong with it.
  # For whatever has a @prompt, and a @backblaze to sign in with.
  module SignIn
    KEYS_PAGE = "https://secure.backblaze.com/app_keys.htm"

    private

    def ask_for_master
      @prompt.say "", "On #{KEYS_PAGE} generate a new master application key.",
                  "If something else already uses your master key, a new one will stop it working.", ""
      sign_in
    end

    def sign_in
      @backblaze.call(Segue::Backblaze::Key.new(@prompt.ask("Key ID?"), @prompt.secret("Application key?")))
    rescue Segue::Backblaze::Failure => e
      @prompt.say "#{e.message}."
      retry if @prompt.agree?("Try again?", default: true)
      raise
    end

    # Asks until there's a key with nothing wrong with it.
    def checked(account = nil)
      loop do
        account ||= sign_in
        problem = yield account
        return account unless problem

        @prompt.say "#{problem}."
        raise self.class::Failure, "nothing was changed" unless @prompt.agree?("Try another key?", default: true)

        account = nil
      end
    end

    # For the app, which should be able to do no more than play from one bucket.
    def problem_playing(account, name = account.only_bucket)
      return "That key isn't limited to #{name || "one bucket"}" unless name && account.only_bucket == name
      return "That key can change your music, so it's not one to put on a phone" if account.writes?

      "That key can't read files" unless account.plays?
    end
  end
end
