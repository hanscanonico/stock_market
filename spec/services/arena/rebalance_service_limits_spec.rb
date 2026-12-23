# frozen_string_literal: true

require "rails_helper"

# docs/adr/0025-exit-limits.md, on the live engine; the parity spec holds the backtests to it.
RSpec.describe Arena::RebalanceService do
  let(:monday) { Date.new(2026, 11, 30) }
  let(:round) { create(:arena_round, agent: agent, started_on: monday, ends_on: monday + 30, cash_balance: 100_000) }
  let(:agent) { create(:arena_agent, strategy_key: "custom_rules", config: config) }
  let(:config) { { "category" => "stock", "top_n" => 1, "rank_by" => "strongest", "buy" => [rising], "sell" => [], **limits } }
  let(:limits) { { "stop_loss" => 10 } }
  let(:rising) do
    { "indicator_kind" => "sma", "period" => 20, "output" => "value", "comparator" => "is_above", "threshold" => 20 }
  end
  let!(:stock) { create(:stock, symbol: "NVDA") }

  before do
    ((monday - 30)..(monday - 1)).each { |date| create(:stock_value, asset: stock, date: date, base_price: 100) }
  end

  def close_at(price, on:)
    create(:stock_value, asset: stock, date: on, base_price: price)
    described_class.call(round: round, on: on)
  end

  # The buy rule holds above 20 and not above 500.
  def with_threshold(threshold)
    agent.update_column(:config, config.merge("buy" => [rising.merge("threshold" => threshold)]))
    round.reload
    yield
  ensure
    agent.update_column(:config, config)
    round.reload
  end

  def sides = round.trades.order(:id).pluck(:side)

  it "sells at the first close below the stop-loss, though the buy rule still holds" do
    close_at(100, on: monday)
    close_at(91, on: monday + 1)
    expect(sides).to eq(["buy"])

    close_at(90, on: monday + 2)
    expect(sides).to eq(%w[buy sell])
  end

  it "waits to buy it back until the buy rule has stopped holding", :aggregate_failures do
    close_at(100, on: monday)
    close_at(80, on: monday + 1)
    close_at(85, on: monday + 2)
    expect(sides).to eq(%w[buy sell])
    expect(round.reload.resting_asset_ids).to eq([stock.id])

    with_threshold(500) { close_at(85, on: monday + 3) }
    expect(round.reload.resting_asset_ids).to be_empty

    close_at(85, on: monday + 4)
    expect(sides).to eq(%w[buy sell buy])
  end

  it "keeps resting over a day without a price" do
    coin = create(:crypto, symbol: "BTC-USD")
    close_at(100, on: monday)
    close_at(80, on: monday + 1)
    create(:stock_value, asset: coin, date: monday + 2)

    described_class.call(round: round, on: monday + 2)

    expect(round.reload.resting_asset_ids).to eq([stock.id])
  end

  it "gives the freed place to another asset the rules like, the same day" do
    other = create(:stock, symbol: "AMD")
    ((monday - 30)..(monday + 1)).each { |date| create(:stock_value, asset: other, date: date, base_price: 90) }
    close_at(110, on: monday)

    close_at(95, on: monday + 1)

    expect(round.positions.status_open.map(&:asset)).to eq([other])
  end

  it "doesn't take a split for a loss" do
    close_at(100, on: monday)
    stock.asset_values.update_all("close = close / 4")

    close_at(25, on: monday + 1)

    expect(sides).to eq(["buy"])
  end

  context "with a profit target and no sell rule" do
    let(:limits) { { "take_profit" => 20 } }

    it "outlasts the buy rule and sells at the target", :aggregate_failures do
      close_at(100, on: monday)
      with_threshold(500) do
        close_at(119, on: monday + 1)
        expect(sides).to eq(["buy"])

        close_at(120, on: monday + 2)
        expect(sides).to eq(%w[buy sell])
      end
    end
  end
end
