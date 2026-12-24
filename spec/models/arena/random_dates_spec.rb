# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RandomDates do
  def verdict(beaten_pct)
    described_class.new(random_beaten_pct: beaten_pct, random_low_value: 1, random_median_value: 2, random_high_value: 3).verdict
  end

  it "calls rare what one random result in twenty does better than, and poor what nineteen do", :aggregate_failures do
    expect([95, 99.9].map { |pct| verdict(pct) }).to all(eq(:rare))
    expect([0, 5].map { |pct| verdict(pct) }).to all(eq(:poor))
  end

  it "tells the results in between by the side of the middle they are on", :aggregate_failures do
    expect([50, 94.9].map { |pct| verdict(pct) }).to all(eq(:common))
    expect([5.1, 49.9].map { |pct| verdict(pct) }).to all(eq(:behind))
  end
end
