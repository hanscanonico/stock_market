# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::WhatDecided do
  let(:ends_on) { Date.new(2026, 12, 20) }
  let(:stake) { 100_000 }

  # +purchases+ is { symbol => result }, each bought for $10,000 and sold, so the result is all the agent made.
  def entrant(name, rank, purchases)
    result = purchases.values.sum
    round = create(:arena_round, :settled, agent: create(:arena_agent, name: name), started_on: ends_on - 6,
                                           ends_on: ends_on, rank: rank, final_value: stake + result,
                                           return_pct: result * 100.0 / stake, benchmark_return_pct: 0)
    purchases.each do |symbol, made|
      asset = Asset.find_by(symbol: symbol) || create(:stock, symbol: symbol)
      create(:arena_trade, round: round, asset: asset, side: "buy", cash_delta: -10_000, fee: 0)
      create(:arena_trade, round: round, asset: asset, side: "sell", cash_delta: 10_000 + made, fee: 0)
    end
    create(:arena_snapshot, round: round, date: ends_on + 1)
  end

  def decided = described_class.build(Arena::FinishedRound.find("week", ends_on))

  def symbols(verdict) = [verdict.purchases.best, verdict.costliest.purchase].map { |purchase| purchase.asset.symbol }

  it "says one purchase decided the round, the winner's best having made more than its whole gain", :aggregate_failures do
    entrant("Opus", 1, "FTNT" => 9_514, "GNRC" => -2_185, "AAPL" => -1_000)
    entrant("Sonnet", 2, "FTNT" => 9_514, "CRWD" => -1_932, "MSFT" => -2_000)
    entrant("Haiku", 3, "NET" => 1_548, "ZS" => -2_257)

    verdict = decided.verdict

    expect(verdict).to have_attributes(kind: :one_purchase, shared_with: [have_attributes(rank: 2)])
    expect(symbols(verdict)).to eq(%w[FTNT ZS])
    expect(decided.rows.map { |row| row.round.rank }).to eq([1, 2, 3])
  end

  it "gives the best purchase's share of the gain, others having made money too" do
    entrant("Opus", 1, "FTNT" => 2_000, "GNRC" => 1_000)
    entrant("Sonnet", 2, "FTNT" => -500)

    expect(decided.verdict).to have_attributes(kind: :spread, shared_with: [])
  end

  it "tells a losing winner's worst purchase, and the round's costliest if another" do
    entrant("Opus", 1, "FTNT" => 500, "GNRC" => -900)
    entrant("Sonnet", 2, "CRWD" => -3_000)

    expect(decided.verdict).to have_attributes(kind: :lost, costliest: have_attributes(purchase: have_attributes(result: -3_000)))
  end

  it "leaves out the costliest purchase if it is the losing winner's own" do
    entrant("Opus", 1, "GNRC" => -900)
    entrant("Sonnet", 2, "CRWD" => -100)

    expect(decided.verdict).to have_attributes(kind: :lost, costliest: nil)
  end

  it "counts a single purchase that made the whole gain as the best share of it" do
    entrant("Opus", 1, "FTNT" => 2_000)

    expect(decided.verdict).to have_attributes(kind: :spread, costliest: nil)
  end

  it "names no other agent for a losing winner's best purchase" do
    entrant("Opus", 1, "FTNT" => 500, "GNRC" => -900)
    entrant("Sonnet", 2, "FTNT" => 700)

    expect(decided.verdict).to have_attributes(kind: :lost, shared_with: [])
  end

  it "gives no verdict for a winner whose holdings have no settled value, and says why" do
    entrant("Opus", 1, "FTNT" => 500)
    winner = Arena::Round.find_by!(rank: 1)
    create(:arena_position, round: winner, settled_usd_value: nil)
    entrant("Sonnet", 2, "GNRC" => -900)

    expect(decided).to have_attributes(verdict: nil, silence: :unvalued, unvalued: [winner],
                                       rows: [have_attributes(round: have_attributes(rank: 2))])
  end

  it "says the winner traded nothing" do
    entrant("Opus", 1, {})
    entrant("Sonnet", 2, "GNRC" => -900)

    expect(decided).to have_attributes(verdict: nil, silence: :no_trades, unvalued: [])
  end

  it "keeps quiet about a verdict it gave" do
    entrant("Opus", 1, "FTNT" => 500)

    expect(decided.silence).to be_nil
  end

  it "says nothing of a round whose agents bought nothing", :aggregate_failures do
    entrant("Opus", 1, {})

    expect(decided.verdict).to be_nil
    expect(decided).not_to be_any
  end
end
