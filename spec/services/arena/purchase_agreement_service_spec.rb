# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PurchaseAgreementService do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:stock) { create(:stock, symbol: "PANW") }
  let(:rounds) do
    %w[claude_haiku claude_sonnet claude_opus].index_with do |key|
      %w[week month].map { |horizon| create(:arena_round, agent: create(:arena_agent, strategy_key: key, horizon: horizon)) }
    end
  end

  before do
    close(create(:etf, symbol: "SPY"), 0 => 100, 1 => 102, 2 => 104)
    close(stock, 0 => 50, 1 => 55, 2 => 45)
  end

  def close(asset, closes)
    closes.each { |day, price| create(:stock_value, asset: asset, date: monday + day, base_price: price) }
  end

  def buy(asset, by:, day: 0, sold: nil, rounds_of: 0)
    create(:arena_position, round: rounds.fetch("claude_#{by}")[rounds_of], asset: asset, entry_date: monday + day,
                            entry_price: 1, status: sold ? "closed" : "open", exit_date: sold && (monday + sold),
                            exit_price: sold && 9)
  end

  def rows = described_class.call(round_ids: rounds.values.flatten.map(&:id))

  it "counts an asset bought by several models on a day once, at the average of its purchases" do
    buy(stock, by: :haiku, sold: 1)
    buy(stock, by: :sonnet)

    expect(rows.sole).to have_attributes(models: 2, cases: 1, beat: 0, change: 0, benchmark: 3, beat_pct: 0)
  end

  it "does not take two rounds of one model for two models" do
    buy(stock, by: :opus, sold: 1)
    buy(stock, by: :opus, sold: 1, rounds_of: 1)

    expect(rows.sole).to have_attributes(models: 1, cases: 1, beat: 1, beat_pct: 100)
  end

  it "keeps purchases of other days and other assets apart" do
    other = create(:stock, symbol: "NET")
    close(other, 0 => 10, 2 => 20)
    buy(stock, by: :haiku)
    buy(stock, by: :opus, day: 1)
    %i[haiku sonnet opus].each { |model| buy(other, by: model) }

    expect(rows.map { |row| [row.models, row.cases, row.beat] }).to eq([[1, 1, 0], [2, 1, 0], [3, 1, 1]])
  end

  it "counts a model that already held the asset, and not one that had sold it", :aggregate_failures do
    buy(stock, by: :haiku)
    buy(stock, by: :sonnet, sold: 1)
    buy(stock, by: :opus, day: 1)

    # Day 0: Haiku and Sonnet. Day 1: Opus buys, Haiku holds, Sonnet sells.
    expect(rows.sole).to have_attributes(models: 2, cases: 2)
  end

  it "does not count a model whose round ended before that day" do
    create(:arena_snapshot, round: rounds.fetch("claude_haiku").first, date: monday)
    rounds.fetch("claude_haiku").first.update!(status: "settled")
    buy(stock, by: :haiku)
    buy(stock, by: :opus, day: 1)

    expect(rows.sole).to have_attributes(models: 1, cases: 1, change: be_within(0.01).of(-18.18))
  end

  it "counts a holder whose own purchase has no later close" do
    rarely_priced = create(:stock, symbol: "NET")
    close(rarely_priced, 0 => 10, 2 => 20)
    buy(rarely_priced, by: :haiku)
    buy(rarely_priced, by: :sonnet, sold: 1)

    expect(rows.sole).to have_attributes(models: 2, cases: 1, change: 100)
  end

  it "does not count a model that sold on the day it bought" do
    buy(stock, by: :haiku)
    buy(stock, by: :sonnet, sold: 0)

    expect(rows.sole).to have_attributes(models: 1, cases: 1, change: -10)
  end

  it "leaves out a case without a later close" do
    buy(stock, by: :haiku, day: 2)

    expect(rows).to be_empty
  end
end
