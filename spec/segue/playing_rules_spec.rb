# frozen_string_literal: true

require "support/playing_rules"

RSpec.describe PlayingRules do
  it "has the examples the apps test against up to date" do
    expect(File.read(described_class::FILE)).to eq(described_class.to_json),
                                                "The playing rules have changed. If that's meant, run `rake rules` " \
                                                "and copy #{described_class::FILE} to the apps."
  end
end
