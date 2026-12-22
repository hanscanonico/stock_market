# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ClaudePage do
  subject(:page) { described_class.build }

  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week") }
  let(:haiku) { create(:arena_agent, strategy_key: "claude_haiku", horizon: "month") }
  let(:monkey) { create(:arena_agent, strategy_key: "random_monkey", horizon: "week") }
  let(:sunday) { Date.new(2026, 11, 8) }

  def finished(agent, made:, index:, ends_on: sunday, started_on: ends_on - 6)
    create(:arena_round, agent: agent, horizon: agent.horizon, status: "settled", started_on: started_on, ends_on: ends_on,
                         return_pct: made, benchmark_return_pct: index)
  end

  it "counts the finished rounds that beat the S&P 500, model by model and together" do
    finished(opus, made: 3, index: 1)
    finished(opus, made: -2, index: 1, ends_on: sunday + 7)
    finished(haiku, made: 0, index: 1, ends_on: Date.new(2026, 11, 30), started_on: Date.new(2026, 11, 1))

    expect(page.tallies.map { |tally| [tally.name, tally.beaten, tally.finished, tally.average_edge] })
      .to eq([["Claude Haiku", 0, 1, -1], ["Claude Opus", 1, 2, -0.5]])
    expect(page.claude).to have_attributes(beaten: 1, finished: 3)
    expect(page.since).to eq(Date.new(2026, 11, 1))
  end

  it "holds the random agent to the rounds a Claude agent played, whenever each one joined" do
    finished(opus, made: 0, index: 1, started_on: sunday - 2)
    finished(monkey, made: 5, index: 1)
    finished(monkey, made: 5, index: 1, ends_on: sunday - 7)

    expect(page.baseline).to have_attributes(beaten: 1, finished: 1)
    expect(page.since).to eq(sunday - 2)
  end

  it "leaves out users' agents, retired ones and rounds still running" do
    finished(create(:arena_agent, strategy_key: "claude_opus", horizon: "week", active: false), made: 3, index: 1)
    create(:arena_round, agent: opus, started_on: sunday)

    expect(page).not_to be_finished
    expect(page.baseline).to be_nil
  end

  {
    "behind" => [[0, 1], [0, 1], [2, 1]],
    "level" => [[0, 1], [2, 1]],
    "ahead" => [[2, 1], [2, 1], [0, 1]]
  }.each do |verdict, rounds|
    it "answers #{verdict} for #{rounds.count { |made, index| made > index }} wins in #{rounds.size} rounds" do
      rounds.each_with_index { |(made, index), week| finished(opus, made: made, index: index, ends_on: sunday + (7 * week)) }

      expect(page.verdict).to eq(verdict)
    end
  end
end
