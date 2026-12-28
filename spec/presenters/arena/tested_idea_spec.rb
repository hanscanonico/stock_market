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

  it "says whether the idea did better than simply holding, or lost money" do
    returns = { 5.1 => :beat, 4.9 => :behind, 0 => :behind, -0.1 => :lost }
    verdicts = returns.keys.map { |made| described_class.new(example: nil, test: build_stubbed(:arena_backtest, :example, total_return_pct: made)).verdict }

    expect(verdicts).to eq(returns.values)
  end
end
