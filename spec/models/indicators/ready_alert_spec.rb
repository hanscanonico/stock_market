# frozen_string_literal: true

require "rails_helper"

RSpec.describe Indicators::ReadyAlert do
  described_class::ALL.each do |key, settings|
    it "has settings that make an alert, for #{key}" do
      expect(build(:indicator_alert, threshold: nil, **settings)).to be_valid
    end
  end

  it "crosses the averages that the page of the golden and death crosses follows", :aggregate_failures do
    periods = [Articles::AverageCrossesService::FAST, Articles::AverageCrossesService::SLOW]
    expect(described_class.fetch(:golden_cross).values_at(:period, :compare_period)).to eq(periods)
    expect(described_class.fetch(:death_cross).values_at(:period, :compare_period)).to eq(periods)
  end
end
