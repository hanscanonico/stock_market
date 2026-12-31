# frozen_string_literal: true

require "rails_helper"

RSpec.describe DogsOfTheDow::IndexPage do
  def year(number, average, fund)
    dogs = [DogsOfTheDow::YearsService::Dog.new(symbol: "A", yield: 3.0, change: average)]
    DogsOfTheDow::YearsService::Year.new(year: number, dogs: dogs, fund: fund, beaten_share: 50.0, as_of: Date.new(number, 12, 31),
                                         finished: true, ranked_on: nil, provisional: false)
  end

  describe DogsOfTheDow::IndexPage::Record do
    it "compounds the years into a yearly return for the ten and for the fund", :aggregate_failures do
      record = described_class.new(years: [year(2024, 10.0, 5.0), year(2025, -10.0, 5.0)])

      expect(record.yearly).to be_within(0.001).of((((1.1 * 0.9)**0.5) - 1) * 100)
      expect(record.fund_yearly).to be_within(0.001).of(5.0)
      expect([record.ahead, record.total, record.first_year, record.last_year]).to eq([1, 2, 2024, 2025])
    end

    it "answers by how many years the ten came out ahead", :aggregate_failures do
      expect(described_class.new(years: [year(2025, 6.0, 5.0)]).answer).to eq(:all)
      expect(described_class.new(years: [year(2025, 5.0, 5.0)]).answer).to eq(:none)
      expect(described_class.new(years: [year(2024, 6.0, 5.0), year(2025, 4.0, 5.0)]).answer).to eq(:some)
    end
  end

  describe "#chart" do
    def chart_of(*years)
      allow(DogsOfTheDow::YearsService).to receive(:call).and_return(years)
      described_class.build.chart
    end

    it "keeps the place of a finished year that lacks a close, and leaves out the year under way" do
      chart = chart_of(year(2023, 10.0, 5.0), year(2024, nil, 3.0), year(2025, -1.0, 4.0), year(2026, 2.0, 1.0).with(finished: false))

      expect(chart.values).to eq(2023 => [10.0, 5.0], 2024 => [nil, 3.0], 2025 => [-1.0, 4.0])
    end

    it "draws nothing without a full year" do
      expect(chart_of(year(2025, nil, 4.0), year(2026, 2.0, 1.0).with(finished: false))).to be_nil
    end
  end
end
