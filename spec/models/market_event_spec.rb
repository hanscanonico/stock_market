# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketEvent do
  it "gives each event its own address" do
    expect(described_class::ALL.map(&:slug).uniq.size).to eq(26)
  end

  it "finds an event by its address, and nothing for another one", :aggregate_failures do
    expect(described_class.find("falls-10-percent-in-a-week")).to have_attributes(kind: :week, up: false, size: 10)
    expect(described_class.find("7-higher-closes-in-a-row")).to have_attributes(kind: :streak, up: true, size: 7)
    expect(described_class.find("falls-11-percent-in-a-week")).to be_nil
    expect(described_class.find({ "a" => 1 })).to be_nil
  end

  it "names only ready alerts that exist" do
    expect(described_class::ALL.filter_map(&:ready_alert)).to all(satisfy { Indicators::ReadyAlert::ALL.key?(it) })
  end

  it "counts every golden and death cross, and every other event once per episode" do
    expect(described_class::ALL.reject(&:episodic?).map(&:slug)).to eq(%w[death-cross golden-cross])
  end

  describe "the questions that search engines may index" do
    it "are about events that exist and assets that we follow", :aggregate_failures do
      expect(described_class::INDEXED.values.flatten).to all(be_a(described_class))
      expect(described_class::INDEXED.keys).to all(satisfy { Asset.tracked_symbol?(it) })
    end

    it "are a small set, with the S&P 500 questions that the pages on big moves and streaks link to", :aggregate_failures do
      expect(described_class::INDEXED.values.sum(&:size)).to eq(74)
      expect(described_class::INDEXED["^GSPC"].map(&:slug)).to include("falls-3-percent-in-a-day", "5-lower-closes-in-a-row")
    end
  end
end
