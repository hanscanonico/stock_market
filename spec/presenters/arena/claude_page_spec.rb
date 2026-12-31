# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ClaudePage do
  subject(:page) { described_class.build }

  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week") }
  let(:haiku) { create(:arena_agent, strategy_key: "claude_haiku", horizon: "month") }
  let(:monkey) { create(:arena_agent, strategy_key: "random_monkey", horizon: "week") }
  let(:monday) { Date.new(2026, 11, 2) }

  def finished(agent, made:, index:, starts: monday, joined: starts)
    create(:arena_round, agent: agent, horizon: agent.horizon, status: "settled", started_on: joined,
                         ends_on: Arena::Calendar.window_for(agent.horizon, starts)[:ends_on],
                         return_pct: made, benchmark_return_pct: index)
  end

  it "counts the finished rounds that beat the S&P 500, model by model and together" do
    finished(opus, made: 3, index: 1)
    finished(opus, made: -2, index: 1, starts: monday + 7)
    finished(haiku, made: 0, index: 1, starts: Date.new(2026, 11, 1))

    expect(page.tallies.map { |tally| [tally.name, tally.beaten, tally.finished, tally.average_edge] })
      .to eq([["Claude Haiku", 0, 1, -1], ["Claude Opus", 1, 2, -0.5]])
    expect(page.claude).to have_attributes(beaten: 1, finished: 3)
    expect(page.since).to eq(Date.new(2026, 11, 1))
  end

  it "averages the share of monkeys that the rounds beat, over those set against them", :aggregate_failures do
    finished(opus, made: 3, index: 1).update!(monkeys_beaten: 800)
    finished(opus, made: -2, index: 1, starts: monday + 7).update!(monkeys_beaten: 100)
    finished(haiku, made: 0, index: 1, starts: Date.new(2026, 11, 1))
    finished(monkey, made: 5, index: 1).update!(monkeys_beaten: 990)

    expect(page.monkeys).to eq(Arena::MonkeyPlace.new(beaten: 450))
    expect(page.tallies.to_h { |tally| [tally.name, tally.monkeys&.beaten] })
      .to eq("Claude Haiku" => nil, "Claude Opus" => 450, "Random Monkey" => 990)
  end

  it "leaves out a round that an agent joined after its first day" do
    finished(opus, made: 3, index: 1, joined: monday + 2)
    finished(opus, made: 3, index: 1, starts: monday + 7)

    expect(page.claude.finished).to eq(1)
    expect(page.since).to eq(monday + 7)
  end

  it "holds the random agent to the rounds a Claude agent played too" do
    finished(opus, made: 0, index: 1)
    finished(monkey, made: 5, index: 1)
    finished(monkey, made: 5, index: 1, starts: monday - 7)

    expect(page.baseline).to have_attributes(beaten: 1, finished: 1)
  end

  it "keeps the rounds of a retired agent, without a link to its page" do
    opus.update!(active: false)
    finished(opus, made: 3, index: 1)

    expect(page.tallies.sole).to have_attributes(name: "Claude Opus", beaten: 1, agents: [])
  end

  it "leaves out rounds still running" do
    create(:arena_round, agent: opus, started_on: monday)

    expect(page).not_to be_finished
    expect([page.tallies, page.baseline]).to eq([[], nil])
  end

  describe "what was bought" do
    let(:stocks) { create_list(:stock, 10) + create_list(:stock, 2) }
    let(:round) { create(:arena_round, agent: opus, horizon: "week", started_on: monday, ends_on: monday + 6) }

    before { create(:stock_value, asset: create(:etf, symbol: "SPY"), date: monday) }

    def buy(in_round, asset, times = 1)
      create_list(:arena_position, times, round: in_round, asset: asset, entry_date: monday)
    end

    it "lists the ten bought most often, with every one that ties for the last place" do
      stocks.first(9).each { |stock| buy(round, stock, 3) }
      stocks[9..10].each { |stock| buy(round, stock, 2) }
      buy(round, stocks.last)

      expect(page.favourites.map(&:first)).to match_array(stocks.first(11))
    end

    it "holds the random agent to the rounds a Claude agent played too" do
      buy(round, stocks.first)
      [[monday, "open", 2], [monday - 7, "settled", 4]].each do |starts, status, times|
        buy(create(:arena_round, agent: monkey, horizon: "week", status: status, started_on: starts, ends_on: starts + 6),
            stocks.first, times)
      end

      expect(page.random_purchases.bought).to eq(2)
    end

    it "never counts what a user's agent bought" do
      own = create(:arena_agent, strategy_key: "random_monkey", horizon: "continuous", user: create(:user), public: false)
      [round, create(:arena_round, agent: own, horizon: "continuous", ends_on: nil)].each { |each| buy(each, stocks.first) }

      expect([page.purchases.bought, page.random_purchases.bought]).to eq([1, 0])
    end
  end

  {
    "behind" => [[0, 1], [0, 1], [2, 1]],
    "level" => [[0, 1], [2, 1]],
    "ahead" => [[2, 1], [2, 1], [0, 1]]
  }.each do |verdict, rounds|
    it "answers #{verdict} for #{rounds.count { |made, index| made > index }} wins in #{rounds.size} rounds" do
      rounds.each_with_index { |(made, index), week| finished(opus, made: made, index: index, starts: monday + (7 * week)) }

      expect(page.verdict).to eq(verdict)
    end
  end
end
