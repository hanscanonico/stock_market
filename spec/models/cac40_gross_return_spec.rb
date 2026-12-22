# frozen_string_literal: true

require "rails_helper"

RSpec.describe Cac40GrossReturn do
  it "has a close for every month from January 1988 to November 2015" do
    months = described_class::CLOSES.keys

    expect(months).to eq((0..334).map { |i| Date.new(1988, 1, 1) >> i })
  end

  it "agrees with the levels that Euronext published for the end of 2014 and of November 2015", :aggregate_failures do
    expect(described_class::CLOSES[Date.new(2014, 12, 1)]).to be_within(0.1).of(9849.44)
    expect(described_class::CLOSES[Date.new(2015, 11, 1)]).to be_within(0.1).of(11_760.34)
  end
end
