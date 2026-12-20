# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Replay::Market do
  let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 1 }) }
  let(:stock) { create(:stock, symbol: "S0") }
  let(:on) { Date.new(2026, 12, 4) }

  it "gives the newest two bars' volumes, as the live engine's execution prices do" do
    create(:stock_value, asset: stock, date: on - 1, base_price: 15, volume: 74_000)
    create(:stock_value, asset: stock, date: on, base_price: 15, volume: 74_000)
    market = described_class.new(agent: agent, starts_on: on, ends_on: on)

    expect(market.execution_prices([stock.id], on: on).fetch(stock.id))
      .to eq(Arena::ExecutionPricesService.call(asset_ids: [stock.id], on: on).fetch(stock.id))
  end
end
