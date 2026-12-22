# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Strategies::CustomRules do
  let(:assets) { %w[AAA BBB CCC].map { |symbol| build_stubbed(:stock, symbol: symbol) } }
  let(:on) { Date.new(2026, 11, 20) }
  let(:above) { { "indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_above" } }
  let(:buy) { [above.merge("threshold" => 50)] }
  let(:sell) { [] }
  let(:strategy) { described_class.new(config: { "top_n" => 5, "buy" => buy, "sell" => sell, "rank_by" => rank_by }) }
  let(:rank_by) { "strongest" }

  # Each asset's state for each rule, by symbol; its last month's gain ranks it.
  def market(states, gains: {}, closed: [])
    windows = assets.index_with do |asset|
      bars(gain: gains.fetch(asset.symbol, 0), last_on: closed.include?(asset.symbol) ? on - 1 : on)
    end
    instance_double(Arena::StoredMarket).tap do |market|
      allow(market).to receive(:signals) do |universe, rules, **|
        rules.each_with_index.flat_map { |rule, n| universe.map { |a| [[rule, a], states.fetch(a.symbol)[n]] } }.to_h
      end
      allow(market).to receive(:windows) { |wanted, **| windows.slice(*wanted) }
    end
  end

  def bars(gain:, last_on:)
    [Assets::Value.new(close: 100, date: last_on - 1), Assets::Value.new(close: 100 + gain, date: last_on)]
  end

  def rank(market, held: [], **)
    held_ids = assets.select { |asset| held.include?(asset.symbol) }.map(&:id)
    strategy.rank(assets, market: market, on: on, held_ids: held_ids, **).map(&:symbol)
  end

  it "buys the assets every buy rule holds for, the month's strongest first" do
    states = { "AAA" => [:holds], "BBB" => [:does_not_hold], "CCC" => [:holds] }

    expect(rank(market(states, gains: { "AAA" => 1, "CCC" => 9 }))).to eq(%w[CCC AAA])
  end

  context "with the weakest wanted first" do
    let(:rank_by) { "weakest" }

    it "reverses the order" do
      states = { "AAA" => [:holds], "BBB" => [:holds], "CCC" => [:holds] }

      expect(rank(market(states, gains: { "AAA" => 1, "BBB" => -3, "CCC" => 9 }))).to eq(%w[BBB AAA CCC])
    end
  end

  it "keeps a holding ahead of stronger matches until its buy rule stops holding" do
    states = { "AAA" => [:holds], "BBB" => [:does_not_hold], "CCC" => [:holds] }

    expect(rank(market(states, gains: { "CCC" => 9 }), held: %w[AAA BBB])).to eq(%w[AAA CCC])
  end

  it "neither buys nor sells on an answer the data can't give" do
    states = { "AAA" => [:cant_tell], "BBB" => [:cant_tell], "CCC" => [:holds] }

    expect(rank(market(states), held: %w[AAA])).to eq(%w[AAA CCC])
  end

  it "neither buys nor sells an asset on a day it has no price" do
    states = { "AAA" => [:does_not_hold], "BBB" => [:holds], "CCC" => [:holds] }

    expect(rank(market(states, closed: %w[AAA BBB]), held: %w[AAA])).to eq(%w[AAA CCC])
  end

  it "takes the last close on a round's first day, whatever another round asked about that day" do
    closed = market({ "AAA" => [:holds], "BBB" => [:holds], "CCC" => [:does_not_hold] }, closed: %w[AAA BBB])

    expect([rank(closed), rank(closed, opening: true), rank(closed)]).to eq([[], %w[AAA BBB], []])
  end

  context "with a sell rule" do
    let(:sell) { [above.merge("threshold" => 70)] }

    it "sells on that rule alone, and doesn't buy the asset back the same day" do
      states = { "AAA" => %i[does_not_hold does_not_hold], "BBB" => %i[holds holds], "CCC" => %i[holds holds] }

      expect(rank(market(states), held: %w[AAA BBB])).to eq(%w[AAA CCC])
    end
  end

  it "puts only its share of the cash in each match" do
    expect(strategy.cash_parts(buys: 1, free_slots: 4)).to eq(4)
  end
end
