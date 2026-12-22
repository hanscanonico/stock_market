# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Stance do
  def stance_of(backtest)
    described_class.after(Arena::Backtest.without_series.with_last_trade.find(backtest.id).last_trade)
  end

  it "holds the asset since a run's last trade was a buy" do
    held = create(:arena_backtest, :example, example_symbol: "SPY", sides: { "2025-03-05" => "buy" })

    expect(stance_of(held)).to eq(described_class.new(held: true, since: Date.new(2025, 3, 5)))
  end

  it "sits in cash since a run's last trade was a sell" do
    sold = create(:arena_backtest, :example, example_symbol: "QQQ", sides: { "2025-03-05" => "buy", "2025-03-20" => "sell" })

    expect(stance_of(sold)).to eq(described_class.new(held: false, since: Date.new(2025, 3, 20)))
  end

  it "reads the newest round that traded" do
    run = create(:arena_backtest, :example, example_symbol: "SPY", sides: { "2025-03-05" => "sell" })
    round = run.rounds.first.attributes.except("id")
    run.rounds.create!(round.merge("position" => 3, "trades" => []))
    run.rounds.create!(round.merge("position" => 2, "trades" => [{ "executed_on" => "2025-04-02", "side" => "buy" }]))

    expect(stance_of(run)).to eq(described_class.new(held: true, since: Date.new(2025, 4, 2)))
  end

  it "waits in cash before the first trade" do
    run = create(:arena_backtest, :example, example_symbol: "SPY", sides: { "2025-03-05" => "buy" })
    run.rounds.first.update!(trades: [])

    expect(stance_of(run)).to eq(described_class.new(held: false, since: nil))
  end
end
