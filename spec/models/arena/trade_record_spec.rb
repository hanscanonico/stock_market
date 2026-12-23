# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::TradeRecord do
  def trade(side, cash, day, asset_id: 1)
    Arena::Replay::TradeResult.new(executed_on: Date.new(2025, 1, day), asset_id: asset_id, symbol: "SPY", side: side,
                                   shares: 1, price: 1, cash_delta: cash.to_d, fee: 0)
  end

  def record(*trades, days: [Date.new(2025, 1, 1), Date.new(2025, 1, 21)])
    described_class.of(trades, days: days)
  end

  it "counts what each sale brought back after costs, and a position still open in the days invested only" do
    expect(record(trade("buy", -100, 1), trade("sell", 110, 5), trade("buy", -110, 9), trade("sell", 99, 11),
                  trade("buy", -99, 11), trade("sell", 118.8, 13), trade("buy", -118.8, 17)))
      .to have_attributes(closed_trades_count: 3, winning_trades_count: 2, average_win_pct: 15, average_loss_pct: -10,
                          days_invested_pct: 60)
  end

  it "doesn't call a sale at cost a win" do
    expect(record(trade("buy", -100, 1), trade("sell", 100, 5)))
      .to have_attributes(winning_trades_count: 0, average_win_pct: nil, average_loss_pct: 0)
  end

  it "pairs each asset's own trades, and leaves the days out for a run that can hold several", :aggregate_failures do
    several = record(trade("buy", -50, 1), trade("buy", -50, 1, asset_id: 2), trade("sell", 40, 5, asset_id: 2),
                     trade("sell", 60, 9), days: nil)

    expect(several).to have_attributes(closed_trades_count: 2, average_win_pct: 20, average_loss_pct: -20,
                                       days_invested_pct: nil)
    expect(several.win_rate_pct).to eq(50)
  end

  it "leaves out a buy too small to cost a cent" do
    expect(record(trade("buy", 0, 1), trade("sell", 0, 5))).to have_attributes(closed_trades_count: 0, average_loss_pct: nil)
  end

  it "has no share of days for a run of one day" do
    expect(record(trade("buy", -100, 1), days: [Date.new(2025, 1, 1)] * 2).days_invested_pct).to be_nil
  end

  it "is empty until something is sold", :aggregate_failures do
    expect(record).not_to be_any
    expect(record(trade("buy", -100, 11))).to have_attributes(any?: false, days_invested_pct: 50)
  end

  it "gives a rate from five closed trades on", :aggregate_failures do
    trades = (1..5).flat_map { |n| [trade("buy", -100, n), trade("sell", 101, n + 1)] }

    expect(record(*trades.first(8))).not_to be_enough
    expect(record(*trades)).to be_enough
  end
end
