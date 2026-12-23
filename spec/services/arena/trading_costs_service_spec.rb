# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::TradingCostsService do
  # A purchase that doubles, then a sale: what a replay pays and what it would have kept for free.
  def store(fees)
    bought = Arena::FeeSchedule.buy(cash: 100_000.to_d, close: 50, fees: fees)
    sold = Arena::FeeSchedule.sell(shares: bought.shares, close: 100, fees: fees)
    create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY", final_value: sold.proceeds,
                                      benchmark: [["2025-03-03", 100_000.0], ["2025-04-30", 199_000.0]],
                                      benchmark_return_pct: 99).tap do |test|
      trades = [{ side: "buy", cash_delta: -bought.cost, fee: bought.fee }, { side: "sell", cash_delta: sold.proceeds, fee: sold.fee }]
      test.rounds.create!(position: 1, started_on: test.starts_on, status: "open", starting_cash: 100_000, fees_paid: 0,
                          trades_count: 2, trades: trades)
    end
  end

  it "finds what the same orders leave without costs, whatever the test charged", :aggregate_failures do
    store(Arena::FeeSchedule::Fees.new(commission_bps: 25, slippage_bps: 20))
    costs = described_class.call.sole

    expect(costs).to have_attributes(key: "golden_cross", symbol: "SPY", orders: 2)
    expect(costs.free_value).to be_within(0.01).of(200_000)
    expect(costs.paid_pct).to be_within(0.002).of(0.45)
    expect(costs.orders_a_year).to be_within(0.1).of(12.6)
  end

  it "takes the cost of every order from the strategy, and of one from holding", :aggregate_failures do
    store(Arena::FeeSchedule.for("stock"))
    costs = described_class.call.sole

    expect(costs.value_at(1)).to be_within(0.01).of(200_000 * 0.99 * 0.99)
    expect(costs.lost_pct_at(1)).to be_within(0.0001).of(1.99)
    expect([0, 0.25, 0.5, 1].map { |cost_pct| costs.beat_holding_at?(cost_pct) }).to eq([true, true, false, false])
  end

  it "leaves out a test that never traded, or whose orders can't be read", :aggregate_failures do
    test = create(:arena_backtest, :example, example_key: "golden_cross", example_symbol: "SPY")
    expect(described_class.call).to be_empty

    test.rounds.create!(position: 1, started_on: test.starts_on, status: "open", starting_cash: 100_000, fees_paid: 0,
                        trades_count: 1, trades: [{ side: "buy" }])
    test.touch(:finished_at)
    expect(described_class.call).to be_empty
  end

  it "leaves out a test without holding to compare with" do
    store(Arena::FeeSchedule.for("stock")).update!(benchmark_return_pct: nil)

    expect(described_class.call).to be_empty
  end

  # The page rests on this: every order moves the whole portfolio, and none depends on the costs.
  it "finds what a replay without costs reaches", :aggregate_failures do
    seed_asset_values(create(:crypto, symbol: "BTC-USD"), (Date.new(2024, 3, 1)..Date.new(2025, 4, 30)).to_a) do |_date, i|
      close = 100 + (Math.sin(i / 15.0) * 20) + (i * 0.05)
      { open: close, close: close }
    end
    example = Arena::Example.find("crypto_trend", "BTC-USD")
    Arena::ExampleBacktestService.call(example: example)
    free = example.result.agent.tap { |agent| agent.config = agent.config.merge("frictionless" => true) }
    run = Arena::ReplayService.call(agent: free, starts_on: example.result.starts_on, ends_on: example.result.data_through)
    costs = described_class.call.sole

    expect(costs.orders).to be > 4
    expect(costs.free_value).to be_within(1).of(run.equity.last.last.to_f)
    expect(costs.free_value).to be > costs.final_value + 1_000
  end
end
