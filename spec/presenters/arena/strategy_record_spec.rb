# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::StrategyRecord do
  subject(:record) { described_class.build("week") }

  let(:monday) { Date.new(2026, 9, 7) }

  # +gaps+ are the points by which each round, one per week, ended ahead of the S&P 500 or behind it.
  def played(strategy, *gaps, horizon: "week", from: monday, **agent)
    agent = create(:arena_agent, strategy_key: strategy, horizon: horizon, **agent)
    gaps.each_with_index do |gap, week|
      create(:arena_round, :on_record, agent: agent, day: from + (7 * week), return_pct: 1 + gap, rank: gap == 9 ? 1 : 2)
    end
    agent
  end

  it "ranks the strategies by the share of rounds that beat the S&P 500, then by the average gap", :aggregate_failures do
    played("goldbug", 1, 1, 1, -1, -1)
    played("dog_of_week", 9, 9, 1, -1, -1)
    played("random_monkey", 1, 1, 1, 1, -1, -1, -1, -1, from: monday - 21)

    expect(record.tallies.map { |tally| [tally.name, tally.beaten, tally.finished, tally.average_edge, tally.wins] })
      .to eq([["Dog Catcher", 3, 5, 3.4, 2], ["Gold Bug", 3, 5, 0.2, 0], ["Random Monkey", 4, 8, 0, 0]])
    expect(record).to have_attributes(beaten_pct: 1000.0 / 18, rounds_count: 8, since: monday - 21)
    expect(record.ahead.map(&:strategy_key)).to eq(%w[dog_of_week goldbug])
    expect(record.baseline.beaten).to eq(4)
  end

  it "leaves out other lengths, agents of users and strategies with too few rounds" do
    played("goldbug", 1, 1, 1, 1)
    played("dog_of_week", 1, 1, 1, 1, 1, horizon: "two_weeks")
    played("momentum_5d", 1, 1, 1, 1, 1, user: create(:user, :pro))

    expect(record).not_to be_any
  end

  it "keeps the rounds of a retired agent without linking to it" do
    played("goldbug", 1, 1, 1, 1, 1, active: false)

    expect(record.tallies.first).to have_attributes(finished: 5, agents: [])
  end

  it "agrees with the leaderboard and the agent's page, which leave out a round joined late too", :aggregate_failures do
    agent = played("goldbug", 9, 1, 1, 1, 1, -1)
    agent.rounds.order(:started_on).first.update!(started_on: monday + 3)
    row = Arena::LeaderboardPage.build(params: { horizon: "week" }).rows.first
    agent_page = Arena::AgentPage.build(slug: agent.slug, viewer: nil, paginate: nil)

    expect(record.tallies.first).to have_attributes(beaten: 4, finished: 5, wins: 0)
    expect(row).to include(beaten_rounds: 4, settled_rounds: 5, wins: 0)
    expect(agent_page).to have_attributes(beaten_count: 4, settled_count: 5)
  end
end
