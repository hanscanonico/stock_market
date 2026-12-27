# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An agent that holds what its owner's assistant picks" do
  include ActiveSupport::Testing::TimeHelpers

  let(:agent) { create(:arena_agent, :private_agent, strategy_key: "assistant_picks", config: { "top_n" => 4 }) }
  let(:apple) { create(:stock, symbol: "AAPL") }
  let(:gold) { create(:etf, symbol: "GLD") }
  let(:bitcoin) { create(:crypto, symbol: "BTC-USD") }
  let(:friday) { Date.new(2026, 12, 11) }
  let(:monday) { friday + 3 }

  # The Arena reads the closes of a day the next morning.
  def close(day, **prices)
    prices.each { |asset, price| create(:stock_value, asset: public_send(asset), date: day, close: price, low: 0) }
    travel_to(day.tomorrow.in_time_zone.change(hour: 10, min: 45)) { Arena::DailyJob.perform_now }
  end

  def pick(*assets, on:, hour: 15, agent: self.agent)
    travel_to(on.in_time_zone.change(hour: hour)) do
      list = Arena::SetPicksService.call(agent: agent, picks: assets.index_with { "Because" }, sent_by: "Claude")
      expect(list.errors.full_messages).to be_empty
    end
  end

  def trades
    made = Arena::Trade.where(round: Arena::Round.where(agent: agent)).includes(:asset).order(:id)
    made.map { |trade| [trade.executed_on, trade.side, trade.asset.symbol, trade.price.to_f] }
  end

  before do
    [friday - 2, friday - 1].each { |day| close(day, apple: 100, gold: 100, bitcoin: 100) }
  end

  it "waits for picks without opening a round" do
    agent
    close(friday, apple: 101, gold: 101, bitcoin: 101)

    expect(agent.rounds).to be_empty
  end

  it "starts at the first close that comes after its picks were sent", :aggregate_failures do
    pick(apple, on: friday)
    close(friday, apple: 110, bitcoin: 110)
    close(friday + 1, bitcoin: 111)
    close(friday + 2, bitcoin: 112)
    expect(agent.rounds).to be_empty

    close(monday, apple: 120, bitcoin: 113)
    expect(agent.rounds.sole.started_on).to eq(monday)
    expect(trades).to eq([[monday, "buy", "AAPL", 120.0]])
  end

  it "buys each pick at its own market's first close after that, with one place's share of the cash", :aggregate_failures do
    pick(apple, bitcoin, on: friday)
    close(friday, apple: 110, bitcoin: 110)
    close(friday + 1, bitcoin: 111)
    close(friday + 2, bitcoin: 112)
    close(monday, apple: 120, bitcoin: 113)

    expect(trades).to eq([[friday + 1, "buy", "BTC-USD", 111.0], [monday, "buy", "AAPL", 120.0]])
    expect(agent.rounds.sole.trades.order(:id).map { |trade| trade.cash_delta.round }).to eq([-25_000, -25_000])
  end

  context "with picks it holds" do
    before do
      pick(apple, gold, on: friday)
      close(monday, apple: 120, gold: 50, bitcoin: 113)
    end

    it "keeps them until others are sent" do
      expect { close(monday + 1, apple: 90, gold: 90, bitcoin: 113) }.not_to(change { trades })
    end

    it "sells what a new list leaves out and buys what it adds, at the closes of the day after", :aggregate_failures do
      pick(gold, bitcoin, on: monday + 1)
      expect { close(monday + 1, apple: 130, gold: 51, bitcoin: 114) }.not_to(change { trades })
      close(monday + 2, apple: 140, gold: 52, bitcoin: 115)

      expect(trades.last(2)).to eq([[monday + 2, "sell", "AAPL", 140.0], [monday + 2, "buy", "BTC-USD", 115.0]])
      expect(agent.current_round.positions.status_open.map { |position| position.asset.symbol }).to contain_exactly("GLD", "BTC-USD")
    end

    it "goes back to cash with an empty list" do
      pick(on: monday + 1)
      close(monday + 2, apple: 140, gold: 52, bitcoin: 115)

      expect(trades.last(2).map { |trade| trade[1, 2] }).to contain_exactly(%w[sell AAPL], %w[sell GLD])
    end
  end

  it "starts in cash with an empty first list" do
    pick(on: friday)
    close(friday + 1, bitcoin: 111)

    expect(agent.rounds.sole).to have_attributes(started_on: friday + 1, cash_balance: Arena::Round::STARTING_CASH, trades_count: 0)
  end

  it "waits for a close it can use" do
    pick(apple, on: friday)
    close(monday, apple: 0, bitcoin: 113)
    close(monday + 1, apple: 121, bitcoin: 113)

    expect(trades).to eq([[monday + 1, "buy", "AAPL", 121.0]])
  end

  context "with a public agent whose next round starts on a Sunday" do
    let(:agent) { create(:arena_agent, :owned, strategy_key: "assistant_picks", horizon: "month", config: { "top_n" => 1 }) }
    let(:friday) { Date.new(2026, 10, 30) }

    before do
      pick(apple, on: friday - 1)
      close(friday, apple: 110, gold: 110, bitcoin: 110)
    end

    it "buys the picks that stand again, at the last close" do
      close(friday + 1, bitcoin: 111)
      close(friday + 2, bitcoin: 112)

      expect(trades).to eq([[friday, "buy", "AAPL", 110.0], [friday + 2, "buy", "AAPL", 110.0]])
    end

    it "starts on time with new picks too, and buys them at a close that comes after they were sent", :aggregate_failures do
      pick(gold, on: friday + 1)
      close(friday + 1, bitcoin: 111)
      close(friday + 2, bitcoin: 112)
      expect(agent.current_round).to have_attributes(started_on: friday + 2, trades_count: 0, whole?: true)

      close(monday, apple: 111, gold: 130, bitcoin: 113)
      expect(trades.last).to eq([monday, "buy", "GLD", 130.0])
    end
  end
end
