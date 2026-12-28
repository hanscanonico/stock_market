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

  it "works out an asset's quote once a day, however many passes ask for it", :aggregate_failures do
    others = Array.new(2) { |n| create(:stock, symbol: "S#{n + 1}") }
    [stock, *others].each { |asset| seed_asset_values(asset, [on - 1, on]) { |_day, i| { close: 15 + i, volume: 74_000 } } }
    market = described_class.new(agent: agent, starts_on: on - 1, ends_on: on)
    asked = []
    allow(market).to receive(:execution_prices).and_wrap_original do |original, ids, **day|
      asked.concat(ids)
      original.call(ids, **day)
    end

    expect(market.quotes([stock, others.first], on: on - 1).keys).to eq([stock.id, others.first.id])
    expect(market.quotes([others.first, others.last], on: on - 1).keys).to eq([others.first.id, others.last.id])
    expect(asked).to eq([stock, *others].map(&:id))
    expect(market.quotes([stock], on: on).fetch(stock.id)).to have_attributes(close: 16, date: on)
  end
end
