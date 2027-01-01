# frozen_string_literal: true

require "rails_helper"

# The ready-made "buy when the VIX is above 30", worked out by hand on a few trades (docs/adr/0068).
RSpec.describe Arena::ReplayService do
  let(:history) { (Date.new(2025, 1, 1)..Date.new(2025, 3, 31)).to_a }
  let(:weekdays) { history.select(&:on_weekday?) }
  let(:starts_on) { Date.new(2025, 2, 3) }
  let(:ends_on) { Date.new(2025, 3, 31) }
  let(:fees) { 5 / 10_000r }

  let(:fear_on) { Date.new(2025, 2, 14) } # a Friday
  let(:calm_on) { Date.new(2025, 3, 10) } # a Monday

  def vix_close(date)
    return 35 if date.between?(fear_on, fear_on + 3)
    return 18 if date >= calm_on

    date < fear_on ? 15 : 25
  end

  def seed_vix
    vix = create(:asset, symbol: "^VIX", currency: "USD", assetable: build(:assets_index))
    seed_asset_values(vix, weekdays) { |date, _i| { open: vix_close(date), close: vix_close(date) } }
  end

  def replay(symbol)
    config = Arena::RuleTemplate.find("buy_on_fear").config.merge("symbols" => [symbol])
    agent = Arena::Agent.new(strategy_key: "custom_rules", horizon: "continuous",
                             config: Arena::StrategyRegistry.config_for("custom_rules", config))
    described_class.call(agent: agent, starts_on: starts_on, ends_on: ends_on, late_starts: false)
  end

  def trades(run) = run.rounds.flat_map(&:trades).map { |trade| [trade.executed_on, trade.side] }

  it "buys the fund at the close of the day the VIX closes above 30, and sells at that of the day it is under 20" do
    seed_vix
    spy = create(:etf, symbol: "SPY", asset_values_count: weekdays.size)
    seed_asset_values(spy, weekdays) { |_date, i| { open: 100 + i, close: 100 + i } }

    run = replay("SPY")
    bought, sold = [fear_on, calm_on].map { |day| 100 + weekdays.index(day) }

    aggregate_failures do
      expect(trades(run)).to eq([[fear_on, "buy"], [calm_on, "sell"]])
      expect(run.rounds.last.cash_balance.to_f).to be_within(0.01).of(100_000 / (bought * (1 + fees)) * sold * (1 - fees))
    end
  end

  it "buys at Friday's close on a first Saturday only if the coin watched was already up by then" do
    share = create(:stock, symbol: "AAPL", currency: "USD", asset_values_count: weekdays.size)
    seed_asset_values(share, weekdays) { |_date, i| { open: 100 + i, close: 100 + i } }
    jumps_on = Date.new(2025, 2, 14) # a Friday, hours after the share closes
    coin = create(:crypto, symbol: "COIN-USD")
    seed_asset_values(coin, history) { |date, _i| date < jumps_on ? { open: 50, close: 50 } : { open: 90, close: 90 } }
    buy = { "indicator_kind" => "price", "comparator" => "is_above", "threshold" => 70, "watch" => "COIN-USD" }
    agent = Arena::Agent.new(strategy_key: "custom_rules", horizon: "continuous",
                             config: Arena::StrategyRegistry.config_for("custom_rules", { "symbols" => ["AAPL"], "buy" => [buy] }))

    run = described_class.call(agent: agent, starts_on: jumps_on + 1, ends_on: ends_on, late_starts: false)

    expect(trades(run)).to eq([[Date.new(2025, 2, 17), "buy"]])
  end

  it "lets a coin that trades at weekends follow the VIX, which doesn't" do
    seed_vix
    coin = create(:crypto, symbol: "COIN-USD", asset_values_count: history.size)
    seed_asset_values(coin, history) { |_date, i| { open: 50 + i, close: 50 + i } }
    coin_fees = 25 / 10_000r

    run = replay("COIN-USD")
    bought, sold = [fear_on, calm_on].map { |day| 50 + history.index(day) }

    aggregate_failures do
      expect(trades(run)).to eq([[fear_on, "buy"], [calm_on, "sell"]])
      expect(run.rounds.last.cash_balance.to_f).to be_within(0.01)
        .of(100_000 / (bought * 1.002 * (1 + coin_fees)) * sold * 0.998 * (1 - coin_fees))
    end
  end
end
