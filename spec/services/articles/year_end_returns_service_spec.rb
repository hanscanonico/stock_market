# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::YearEndReturnsService do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:other) { create(:index, symbol: "^OTHER", name: "Other Index") }
  let(:periods) { { "^TEST" => [1, 10], "^OTHER" => [1] } }

  before { travel_to Time.zone.local(2027, 1, 2, 9) }

  context "with every last close of 2026 stored" do
    before do
      seed_december_closes(index, 2016..2026, rate: 100)
      seed_december_closes(other, 2024..2026, rate: 100)
    end

    it "reaches the end of 2026" do
      expect(described_class.call(periods: periods).year).to eq(2026)
    end

    it "gives the rate per year and the growth from one last close to another", :aggregate_failures do
      result = described_class.call(periods: periods)

      expect(result.rate("^TEST", 1)).to be_within(0.2).of(100.0)
      expect(result.rate("^TEST", 10)).to be_within(0.05).of(100.0)
      expect(result.growth("^TEST", 10)).to be_within(0.001).of(1024.0)
    end

    it "gives the figures of the trailing table ending on the same close" do
      table = Articles::TrailingReturnsService.call(symbols: ["^TEST"], years: [10], to: Date.new(2026, 12, 31))

      expect(described_class.call(periods: periods).rate("^TEST", 10)).to eq(table.rows.first.cells["^TEST"].annualized)
    end
  end

  context "with one index still waiting for its last close of 2026" do
    before do
      seed_december_closes(index, 2015..2026, rate: 100)
      seed_december_closes(other, 2024..2025, rate: 100)
      seed_last_close(other, change: 100, on: Date.new(2026, 12, 30))
    end

    it "keeps every figure of the sentence at the end of 2025" do
      result = described_class.call(periods: periods)

      expect(result.year).to eq(2025)
      expect(result.rate("^TEST", 10)).to be_within(0.05).of(100.0)
    end
  end

  context "with a hole where a period starts" do
    before do
      seed_december_closes(index, 2015..2026, rate: 100)
      seed_december_closes(other, 2024..2026, rate: 100)
      Assets::Value.where(asset: index, date: Date.new(2016, 12, 31)).delete_all
    end

    it "keeps the year before" do
      expect(described_class.call(periods: periods).year).to eq(2025)
    end
  end

  context "with a history too short for any year" do
    before do
      seed_december_closes(index, 2020..2026, rate: 100)
      seed_december_closes(other, 2024..2026, rate: 100)
    end

    it "gives nothing" do
      expect(described_class.call(periods: periods)).to be_nil
    end
  end

  it "gives nothing for an index never priced" do
    seed_december_closes(index, 2016..2026, rate: 100)
    other

    expect(described_class.call(periods: periods)).to be_nil
  end

  it "gives nothing for a symbol without prices" do
    seed_december_closes(index, 2016..2026, rate: 100)

    expect(described_class.call(periods: periods)).to be_nil
  end
end
