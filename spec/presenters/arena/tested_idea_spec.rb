# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::TestedIdea do
  def store(idea, symbol, **) = create(:arena_backtest, :example, example_key: idea, example_symbol: symbol, **)

  it "has nothing to show until its first test has run, beside simply holding", :aggregate_failures do
    store("golden_cross", "AAPL")
    expect(described_class.build).to be_nil

    store("dip_in_uptrend", "AAPL", benchmark: [], benchmark_return_pct: nil)
    expect(described_class.build).to be_nil
  end

  it "opens on the first idea and asset, and offers the others of the page that have run, in order", :aggregate_failures do
    [%w[rsi_30_70 AAPL], %w[golden_cross AAPL], %w[dip_in_uptrend BTC-USD], %w[dip_in_uptrend AAPL],
     %w[200_day_average NVDA], %w[breakout AAPL], %w[dip_in_uptrend TSLA]].each { |pair| store(*pair) }
    store("dip_in_uptrend", "NVDA", benchmark: [], benchmark_return_pct: nil)
    idea = described_class.build

    expect([idea.name, idea.symbol]).to eq(["Buy the dip", "AAPL"])
    expect(idea.ideas.map { |example| example.template.key }).to eq(%w[dip_in_uptrend golden_cross rsi_30_70])
    expect(idea.assets.map(&:symbol)).to eq(%w[AAPL BTC-USD])
  end

  context "with a stock of the weekly tests" do
    let(:idea) { described_class.find_by_path(slug: "golden-cross", asset: "ko") }

    before do
      %w[golden_cross dip_in_uptrend breakout].each { create(:arena_stock_result, :charted, example_key: it) }
      store("golden_cross", "AAPL")
    end

    it "offers the ideas tested on it, and the assets of the page", :aggregate_failures do
      expect(idea.ideas.map(&:key)).to eq([{ example_key: "dip_in_uptrend", example_symbol: "KO" }, { example_key: "golden_cross", example_symbol: "KO" }])
      expect(idea.assets.map(&:symbol)).to eq(%w[AAPL])
      expect(idea.looked_up).to be(idea.example)
      expect(idea.stocks_count).to eq(1)
    end

    it "draws both at the end of each month, from the same sum" do
      expect(idea.chart.readings.map { |point| [point.date.iso8601, point.amounts] })
        .to eq([["2026-10-21", [100_000, 100_000]], ["2026-10-31", [100_000, 100_000]], ["2026-11-30", [90_000, 160_000]], ["2026-12-21", [150_000, 200_000]]])
    end

    it "has no emails for it, nor a last trade, as it is tested once a week", :aggregate_failures do
      expect(idea).not_to be_own_page
      expect(idea.stance).to be_nil
    end

    it "prefers the test of the last close to the weekly one", :aggregate_failures do
      create(:arena_stock_result, :charted, example_symbol: "AAPL")
      daily = described_class.find_by_path(slug: "golden-cross", asset: "aapl")

      expect(daily).to be_own_page
      expect(daily.looked_up).to be_nil
    end

    it "waits for the monthly values, and lets go of tests that stopped weeks ago" do
      create(:arena_stock_result, example_symbol: "PEP")
      create(:arena_stock_result, :charted, example_symbol: "GONE", data_through: Date.new(2026, 12, 1))
      create(:stock, symbol: "PEP")

      expect(described_class.searchable.pluck(:symbol)).to match_array(%w[KO AAPL])
    end
  end

  it "says whether the idea did better than simply holding, or lost money" do
    returns = { [5.1, 5] => :beat, [4.9, 5] => :behind, [0, 5] => :behind, [-0.1, 5] => :lost, [0, -5] => :beat, [-0.1, -5] => :lost_less }
    verdicts = returns.keys.map do |made, held|
      test = build_stubbed(:arena_backtest, :example, total_return_pct: made, benchmark_return_pct: held)
      described_class.new(example: nil, test: test).verdict
    end

    expect(verdicts).to eq(returns.values)
  end

  it "calls them level if they ended too close to call, and says if both lost money" do
    verdicts = [[104_990, 4.99, 5], [99_990, -0.01, 0]].map do |value, made, held|
      test = build_stubbed(:arena_backtest, :example, final_value: value, total_return_pct: made, benchmark_return_pct: held)
      described_class.new(example: nil, test: test).verdict
    end

    expect(verdicts).to eq(%i[level lost_level])
  end
end
