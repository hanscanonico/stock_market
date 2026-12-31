# frozen_string_literal: true

require "rails_helper"

RSpec.describe FamousPatterns do
  it "says how often luck alone passes the test, for one pattern and for at least one of several", :aggregate_failures do
    expect(described_class.lucky_pass).to be_within(1e-4).of(0.0228)
    expect(described_class.odds_of_luck).to eq(44)
    expect(described_class.odds_of_luck(9)).to eq(5)
    expect(described_class.odds_of_luck(20)).to eq(3)
  end
end
