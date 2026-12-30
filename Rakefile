# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)

require "rubocop/rake_task"

RuboCop::RakeTask.new

desc "Write out the examples that the apps test their playing rules against"
task :rules do
  $LOAD_PATH.unshift(File.expand_path("lib", __dir__))
  require_relative "spec/support/playing_rules"
  File.write(PlayingRules::FILE, PlayingRules.to_json)
end

task default: %i[spec rubocop]
