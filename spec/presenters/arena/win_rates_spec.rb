# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::WinRates do
  subject(:rates) { Arena::SingleAssetResults.build.win_rates }

  def store(key, symbol = "SPY", **fields)
    create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: symbol, **fields)
  end

  it "ranks the strategies on the S&P 500 by win rate, without those that closed too few trades", :aggregate_failures do
    store("golden_cross", winning_trades_count: 3)
    store("breakout")
    store("rsi_30_70", closed_trades_count: 4, winning_trades_count: 4)
    store("macd_crossover", "QQQ")

    expect(rates.rows.map(&:example_key)).to eq(%w[breakout golden_cross])
    expect(rates.extremes.map(&:example_key)).to eq(%w[breakout golden_cross])
  end

  it "counts, among the tests that win most often and among the others, those that beat holding" do
    store("golden_cross")
    store("breakout", total_return_pct: 2)
    store("golden_cross", "QQQ", total_return_pct: 2)
    store("breakout", "QQQ", winning_trades_count: 5)
    store("macd_crossover", "QQQ", winning_trades_count: 1)

    expect(rates.tallies).to eq([{ total: 3, won: 1 }, { total: 2, won: 2 }])
  end

  it "names no strategy and counts nothing while the tests don't differ", :aggregate_failures do
    store("golden_cross")
    store("breakout")

    expect(rates).to be_any
    expect(rates).to have_attributes(extremes: nil, tallies: nil)
  end

  it "has nothing to compare before two strategies have a record" do
    store("golden_cross")
    store("breakout", closed_trades_count: nil)

    expect(rates).not_to be_any
  end
end
