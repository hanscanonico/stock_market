# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::FinishedRound do
  let(:ends_on) { Date.new(2026, 12, 20) }

  def settle(rank:, ends: ends_on, starts: ends - 6, closes: ends + 1, **attributes)
    round = create(:arena_round, :settled, horizon: "week", started_on: starts, ends_on: ends, rank: rank,
                                           benchmark_return_pct: 2, **attributes)
    create(:arena_snapshot, round: round, date: closes)
    round
  end

  describe ".find" do
    it "gathers the rounds that ended together, best first", :aggregate_failures do
      second = settle(rank: 2, return_pct: 1)
      winner = settle(rank: 1, return_pct: 5)
      settle(rank: 1, ends: ends_on - 7)
      create(:arena_round, :settled, horizon: "month", ends_on: ends_on, rank: 1)

      finished = described_class.find("week", ends_on)

      expect(finished.entries).to eq([winner, second])
      expect(finished.winner).to eq(winner)
      expect(finished.beaten_count).to eq(1)
    end

    it "covers the days played, up to the price it closed at", :aggregate_failures do
      settle(rank: 1)
      late = settle(rank: 2, starts: ends_on - 2)

      finished = described_class.find("week", ends_on)

      expect(finished).to have_attributes(started_on: ends_on - 6, closed_on: ends_on + 1, closed_late?: false)
      expect(finished.entries.select { |entry| finished.joined_late?(entry) }).to eq([late])
    end

    it "knows a round that closed weeks after its end" do
      settle(rank: 1, closes: ends_on + 57)

      expect(described_class.find("week", ends_on)).to be_closed_late
    end

    it "gives a round a week to close before calling it late", :aggregate_failures do
      settle(rank: 1, closes: ends_on + 7)
      settle(rank: 1, ends: ends_on - 7, closes: ends_on + 1)

      expect(described_class.find("week", ends_on)).not_to be_closed_late
      expect(described_class.find("week", ends_on - 7)).to be_closed_late
    end

    it "knows the days it went without a turn, but not those that made it close late", :aggregate_failures do
      round = settle(rank: 1, starts: ends_on - 30)
      [30, 29, 10, 9, 0].each { |day| create(:arena_snapshot, round: round, date: ends_on - day) }
      expect(described_class.find("week", ends_on).outage).to eq(Arena::Outage.new(from: ends_on - 28, to: ends_on - 11))

      late = settle(rank: 1, ends: ends_on - 90, closes: ends_on - 40)
      create(:arena_snapshot, round: late, date: ends_on - 91)
      expect(described_class.find("week", ends_on - 90)).to have_attributes(outage: nil, closed_late?: true)
    end

    it "knows a round that nobody played from the day it was due", :aggregate_failures do
      settle(rank: 1, starts: ends_on - 2)
      expect(described_class.find("week", ends_on)).to have_attributes(began_late?: true, due_on: ends_on - 6)

      settle(rank: 2)
      expect(described_class.find("week", ends_on)).not_to be_began_late
    end

    it "counts nobody ahead of a missing benchmark" do
      settle(rank: 1, benchmark_return_pct: nil)

      expect(described_class.find("week", ends_on).beaten_count).to eq(0)
    end

    it "gives the S&P 500 over the whole round, not since a late winner joined" do
      settle(rank: 1, starts: ends_on - 2, benchmark_return_pct: 2)
      settle(rank: 2, benchmark_return_pct: 12)

      expect(described_class.find("week", ends_on).benchmark_return_pct).to eq(12)
    end

    it "is provisional while an active agent has yet to close, but doesn't wait for a retired one", :aggregate_failures do
      settle(rank: 1)
      create(:arena_round, agent: create(:arena_agent, active: false), horizon: "week", ends_on: ends_on)
      expect(described_class.find("week", ends_on)).not_to be_provisional

      create(:arena_round, horizon: "week", ends_on: ends_on)
      expect(described_class.find("week", ends_on)).to be_provisional
    end

    it "raises for a date no round ended on, and for one still open or not ranked yet", :aggregate_failures do
      create(:arena_round, horizon: "week", ends_on: ends_on)
      create(:arena_round, :settled, horizon: "week", ends_on: ends_on, rank: nil)

      expect { described_class.find("week", ends_on) }.to raise_error(ActiveRecord::RecordNotFound)
      expect { described_class.find("week", "2026-13-45") }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe ".recent" do
    it "lists the newest finished rounds of the horizon" do
      3.times { |n| settle(rank: 1, ends: ends_on - (7 * n)) }

      expect(described_class.recent("week", limit: 2).map(&:ends_on)).to eq([ends_on, ends_on - 7])
    end

    it "takes as many queries for ten rounds as for one" do
      settle(rank: 1)
      few = count_queries { described_class.recent("week", limit: 10).each { |round| round.winner.agent.name } }
      9.times { |n| settle(rank: 1, ends: ends_on - (7 * (n + 1))) }
      many = count_queries { described_class.recent("week", limit: 10).each { |round| round.winner.agent.name } }

      expect(many).to eq(few)
    end
  end

  it "steps to the rounds that ended before and after it", :aggregate_failures do
    [0, 7, 14].each { |days| settle(rank: 1, ends: ends_on - days) }

    middle = described_class.find("week", ends_on - 7)

    expect(middle).to have_attributes(previous_ends_on: ends_on - 14, next_ends_on: ends_on)
    expect(described_class.find("week", ends_on).next_ends_on).to be_nil
  end
end
