# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261223170001_fill_in_the_trade_record_of_past_arena_backtests")

RSpec.describe FillInTheTradeRecordOfPastArenaBacktests do
  def migrate = ActiveRecord::Migration.suppress_messages { described_class.new.up }

  def run(*trades, **fields)
    test = create(:arena_backtest, :example, **fields)
    test.rounds.create!(position: 1, started_on: test.starts_on, status: "open", starting_cash: 100_000, fees_paid: 0,
                        trades_count: trades.size, trades: trades.map { |trade| booked(*trade) })
    test
  end

  def booked(side, cash, day, asset_id = 1)
    { side: side, cash_delta: cash.to_s, executed_on: day, asset_id: asset_id }
  end

  def recomputed(test)
    trades = test.rounds.first.trades.map do |trade|
      Arena::Replay::TradeResult.new(asset_id: trade["asset_id"], side: trade["side"], cash_delta: trade["cash_delta"].to_d,
                                     executed_on: Date.iso8601(trade["executed_on"]), symbol: nil, shares: 1, price: 1, fee: 0)
    end
    days = test.equity.map { |day, _| Date.iso8601(day) }.minmax if test.example_symbol
    Arena::TradeRecord.of(trades, days: days)
  end

  it "stores what a new run would, for one asset and for a list", :aggregate_failures do
    single = run(["buy", -100, "2025-03-03"], ["sell", 107, "2025-03-20"], ["buy", -107, "2025-04-01"],
                 ["sell", 100, "2025-04-10"], ["buy", -100, "2025-04-22"], example_symbol: "SPY")
    list = run(["buy", -50, "2025-03-03"], ["buy", -50, "2025-03-03", 2], ["sell", 49, "2025-03-04", 2],
               ["sell", 51, "2025-03-09"], ["buy", 0, "2025-03-10"], ["sell", 0, "2025-03-11"])

    migrate

    expect(single.reload.trade_record).to eq(recomputed(single))
    expect(single.trade_record).to have_attributes(closed_trades_count: 2, winning_trades_count: 1, average_win_pct: 7)
    expect(list.reload.trade_record).to eq(recomputed(list))
    expect(list.trade_record).to have_attributes(closed_trades_count: 2, days_invested_pct: nil)
  end

  it "leaves a test in rounds of a fixed length without a record" do
    weekly = run(["buy", -100, "2025-03-03"], ["sell", 107, "2025-03-05"], horizon: "week")

    migrate

    expect(weekly.reload.trade_record).to be_nil
  end
end
