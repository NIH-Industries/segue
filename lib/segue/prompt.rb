# frozen_string_literal: true

require "io/console"

module Segue
  # Asks things in the terminal.
  class Prompt
    class Closed < StandardError; end

    def initialize(input: $stdin, out: $stdout)
      @input = input
      @out = out
    end

    def say(*lines)
      @out.puts lines
    end

    # Until there's an answer, or the one offered is taken.
    def ask(question, default = nil)
      loop do
        @out.print default ? "#{question} [#{default}] " : "#{question} "
        answer = line(@input.gets)
        return answer unless answer.empty?
        return default if default
      end
    end

    # Without showing it.
    def secret(question)
      loop do
        @out.print "#{question} (it won't show) "
        answer = line(@input.respond_to?(:getpass) && @input.tty? ? @input.getpass : @input.gets)
        return answer unless answer.empty?
      end
    end

    # Which of these, by number, as its place in the list.
    def choose(options, default: nil)
      options.each.with_index(1) { |option, number| @out.puts "  #{number}. #{option}" }
      loop do
        number = ask("Number?", default && (default + 1).to_s).to_i
        return number - 1 if number.between?(1, options.length)
      end
    end

    def agree?(question, default:)
      @out.print "#{question} #{default ? "[Y/n]" : "[y/N]"} "
      answer = line(@input.gets).downcase
      answer.empty? ? default : answer.start_with?("y")
    end

    private

    def line(text)
      raise Closed, "there's nobody to ask" unless text

      text.strip
    end
  end
end
