# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StrategyOutcomesService do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:synced_at) { 2.hours.ago }
  let(:stock) { create(:stock, symbol: "PANW", last_synced_at: synced_at) }
  let(:agent) { create(:arena_agent, strategy_key: "all_weather") }
  let(:round) do
    create(:arena_round, agent: agent, started_on: monday, ends_on: monday + 6, updated_at: 2.hours.ago)
  end

  before do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    close(create(:etf, symbol: "SPY", last_synced_at: synced_at), 100, 100, 100)
    close(stock, 50, 55, 60)
    create(:arena_position, round: round, asset: stock, entry_date: monday)
  end

  def close(asset, *prices)
    prices.each_with_index { |price, day| create(:stock_value, asset: asset, date: monday + day, base_price: price) }
  end

  def outcome = described_class.call(rounds: Arena::Round.where(agent: agent)).sole

  def measurements(&)
    count = 0
    counter = ->(*, payload) { count += 1 if payload[:sql].include?("WITH purchases") }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    count
  end

  it "measures the purchases once while nothing they depend on changes", :aggregate_failures do
    first = outcome

    expect(first).to have_attributes(strategy_key: "all_weather", measured: 1, beat: 1, gap: 20, since: monday)
    expect(measurements { expect(outcome).to eq(first) }).to eq(0)
  end

  it "measures them again after a sync" do
    outcome
    stock.asset_values.find_by(date: monday + 2).update!(close: 70, high: 70)
    stock.update_column(:last_synced_at, Time.current)

    expect(outcome.gap).to eq(40)
  end

  it "measures them again after a purchase" do
    outcome
    other = create(:stock, symbol: "NET", last_synced_at: synced_at)
    close(other, 50, 45, 40)
    create(:arena_position, round: round, asset: other, entry_date: monday)
    round.record_trade!(asset: other, side: "buy", shares: 1, price: 50, cash_delta: -50, fee: 0, executed_on: monday)

    expect(outcome).to have_attributes(measured: 2, beat: 1)
  end

  it "measures them again after a round settles" do
    create(:arena_snapshot, round: round, date: monday + 1)
    outcome
    round.settle!(final_value: 100_000)

    expect(outcome.gap).to eq(10)
  end

  it "keeps the rounds of different agents apart" do
    outcome
    other = create(:arena_round, started_on: monday, ends_on: monday + 6)

    expect(described_class.call(rounds: Arena::Round.where(id: other))).to be_empty
  end
end
