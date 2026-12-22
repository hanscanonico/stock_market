# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261222140000_rank_arena_rounds_that_end_together")

RSpec.describe RankArenaRoundsThatEndTogether do
  let(:sunday) { Date.new(2026, 11, 1) }

  def migrate(direction) = ActiveRecord::Migration.suppress_messages { described_class.new.public_send(direction) }

  def settled(return_pct, benchmark, rank:, started_on: sunday - 6, ends_on: sunday)
    create(:arena_round, :settled, horizon: "week", started_on: started_on, ends_on: ends_on, return_pct: return_pct,
                                   benchmark_return_pct: benchmark, rank: rank)
  end

  it "ranks a late round with the ones it ended with, and back" do
    best = settled(4.8, -1.7, rank: 1)
    last = settled(-0.2, -1.7, rank: 2)
    late = settled(-0.9, -2.6, rank: 1, started_on: sunday - 4)
    rounds = [best, late, last]

    expect { migrate(:up) }.to change { rounds.map { |round| round.reload.rank } }.from([1, 1, 2]).to([1, 2, 3])
    expect { migrate(:down) }.to change { rounds.map { |round| round.reload.rank } }.to([1, 1, 2])
  end

  it "leaves a round whose agents all started together alone" do
    tied = [settled(3.0, 1.0, rank: 2), settled(3.0, 1.0, rank: 1)]

    expect { migrate(:up) }.not_to(change { tied.map { |round| round.reload.rank } })
  end
end
