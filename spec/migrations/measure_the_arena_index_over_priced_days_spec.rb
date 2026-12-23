# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261223030000_measure_the_arena_index_over_priced_days")

RSpec.describe MeasureTheArenaIndexOverPricedDays do
  let(:monday) { Date.new(2026, 11, 9) }
  let(:spy) { create(:etf, symbol: "SPY") }

  before do
    { -3 => 100, 0 => 200, 4 => 110, 7 => 180, 14 => 150, 21 => 165 }.each do |day, close|
      create(:stock_value, asset: spy, date: monday + day, base_price: close)
    end
  end

  def migrate(direction) = ActiveRecord::Migration.suppress_messages { described_class.new.public_send(direction) }

  def settled(return_pct, benchmark, rank:, from: 0, to: 7)
    create(:arena_round, :settled, horizon: "week", started_on: monday + from, ends_on: monday + to - 1, rank: rank,
                                   return_pct: return_pct, benchmark_return_pct: benchmark).tap do |round|
      create(:arena_snapshot, round: round, date: monday + to)
    end
  end

  it "measures the index over the sessions that the agents traded at, and back" do
    round = settled(3, -10, rank: 1)

    expect { migrate(:up) }.to change { round.reload.benchmark_return_pct }.from(-10).to(10)
    expect { migrate(:down) }.to change { round.reload.benchmark_return_pct }.to(-10)
  end

  it "agrees with what the app would now settle" do
    round = settled(3, -10, rank: 1)
    migrate(:up)

    expect(round.reload.benchmark_return_pct).to eq(round.benchmark_return_pct_on(monday + 7).round(4))
  end

  it "keeps the last day of a round that ended once the dates were right, and not the day before" do
    create(:stock_value, asset: spy, date: monday + 13, base_price: 120)
    ended_right = settled(3, -25, rank: 1, to: 14)
    ended_early = settled(3, -40, rank: 1, to: 13)

    expect { migrate(:up) }.to change { [ended_right, ended_early].map { |round| round.reload.benchmark_return_pct } }
      .to([50, 80])
  end

  it "leaves a round without a figure, or whose figure stands, as it was" do
    rounds = [settled(3, nil, rank: 1), settled(3, 10, rank: 2)]

    expect { migrate(:up) }.not_to(change { rounds.map { |round| round.reload.attributes } })
  end

  it "ranks a late joiner again among the agents it ended with" do
    whole = settled(3, -10, rank: 1)
    late = settled(1, 64, rank: 2, from: 4)

    expect { migrate(:up) }.to change { [whole, late].map { |round| round.reload.rank } }.from([1, 2]).to([2, 1])
  end

  it "leaves later rounds and open ones alone" do
    later = settled(3, -7, rank: 1, from: 14, to: 21)
    open = create(:arena_round, horizon: "year", started_on: monday, benchmark_return_pct: nil)

    expect { migrate(:up) }.not_to(change { [later, open].map { |round| round.reload.attributes } })
  end
end
