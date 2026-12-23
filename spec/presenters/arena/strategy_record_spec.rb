# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StrategyRecord do
  subject(:record) { described_class.build("week") }

  let(:monday) { Date.new(2026, 9, 7) }

  # +gaps+ are the points by which each round, one per week, ended ahead of the S&P 500 or behind it.
  def played(strategy, *gaps, horizon: "week", **agent)
    agent = create(:arena_agent, strategy_key: strategy, horizon: horizon, **agent)
    gaps.each_with_index do |gap, week|
      create(:arena_round, :settled, agent: agent, horizon: horizon, started_on: monday + (7 * week),
                                     ends_on: monday + (7 * week) + 6, return_pct: 1 + gap, benchmark_return_pct: 1,
                                     rank: gap == 9 ? 1 : 2)
    end
    agent
  end

  it "ranks the strategies by how often they beat the S&P 500, then by the average gap", :aggregate_failures do
    played("goldbug", 1, 1, 1, -1, -1)
    played("dog_of_week", 9, 9, 1, -1, -1)
    played("random_monkey", 1, 0, -1, -1, -1)

    expect(record.tallies.map { |tally| [tally.name, tally.beaten, tally.finished, tally.average_edge, tally.wins] })
      .to eq([["Dog Catcher", 3, 5, 3.4, 2], ["Gold Bug", 3, 5, 0.2, 0], ["Random Monkey", 1, 5, -0.4, 0]])
    expect(record).to have_attributes(beaten: 7, finished: 15, since: monday)
    expect(record.ahead.map(&:strategy_key)).to eq(%w[dog_of_week goldbug])
    expect(record.baseline.beaten).to eq(1)
  end

  it "leaves out other lengths, agents of users and strategies with too few rounds" do
    played("goldbug", 1, 1, 1, 1)
    played("dog_of_week", 1, 1, 1, 1, 1, horizon: "month")
    played("momentum_5d", 1, 1, 1, 1, 1, user: create(:user, :pro))

    expect(record).not_to be_any
  end

  it "keeps the rounds of a retired agent without linking to it" do
    played("goldbug", 1, 1, 1, 1, 1, active: false)

    expect(record.tallies.first).to have_attributes(finished: 5, agents: [])
  end

  it "agrees with the leaderboard, for a round joined late too" do
    agent = played("goldbug", 1, 1, 1, 1, -1)
    agent.rounds.order(:started_on).first.update!(started_on: monday + 3)
    row = Arena::LeaderboardPage.build(params: { horizon: "week" }).rows.first

    expect(record.tallies.first).to have_attributes(beaten: row[:beaten_rounds], finished: row[:settled_rounds])
  end
end
