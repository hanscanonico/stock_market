# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::ReadyScreen do
  describe "#precision_for" do
    it "never rounds a match onto the threshold", :aggregate_failures do
      overbought = described_class.find("overbought-stocks")
      oversold = described_class.find("oversold-stocks")

      expect([85.678, 70.0158, 70.0012].map { |value| overbought.precision_for(value) }).to eq([2, 2, 3])
      expect([12.3, 29.9951, 29.99996].map { |value| oversold.precision_for(value) }).to eq([2, 3, 5])
    end
  end

  it "has valid criteria for every screen" do
    expect(described_class::ALL.map(&:criteria)).to all(be_valid)
  end
end
