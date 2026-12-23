# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::StochasticCrossesService do
  subject(:result) { described_class.call(symbol: "^GSPC") }

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }

  it "counts what followed each pass of 80 and 20 in a rise and a fall that turn back", :aggregate_failures do
    days = seed_crosses(index)

    expect(result.crosses.keys).to eq(%i[overbought oversold])
    expect(result.crosses[:overbought]).to have_attributes(cases: 2, percent: 50)
    expect(result.crosses[:oversold]).to have_attributes(cases: 2, percent: 0)
    expect(result).to have_attributes(since: 1990, as_of: days.last)
  end

  context "with a chosen slow %K" do
    before { allow(Indicators::StochasticCalculatorService).to receive(:call).and_return(k: slow_k, d: []) }

    let(:slow_k) { [nil, 70, 80, 81, 90, 80, 85, 20, 19, 10, 20, 25, 15] + Array.new(47, 50) }

    it "counts the days it passes 80 or 20, not those on which it touches them or stays beyond", :aggregate_failures do
      days = (Date.new(1990, 1, 2)..).lazy.select(&:on_weekday?).first(60)
      seed_asset_values(index, days) { |_date, i| { close: i == 23 ? 101 : 100 } }

      expect(result.crosses[:overbought]).to have_attributes(cases: 2, percent: 50)
      expect(result.crosses[:oversold]).to have_attributes(cases: 2, percent: 0)
      expect(result.any).to have_attributes(cases: 39)
      bar = have_attributes(high: 105, low: 95)
      expect(Indicators::StochasticCalculatorService).to have_received(:call).with(asset_values: [bar] * 60, period: 14)
    end
  end

  it "keeps its cached result apart from the ADX's" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    index.update!(last_synced_at: Time.current)
    seed_crosses(index)
    Articles::AdxCrossesService.call(symbol: "^GSPC")

    expect(result.crosses.keys).to eq(%i[overbought oversold])
  end

  it "has no result without prices" do
    index
    expect(result).to be_nil
  end
end
