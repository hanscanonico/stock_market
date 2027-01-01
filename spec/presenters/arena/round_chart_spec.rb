# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RoundChart do
  let(:first_day) { Date.new(2026, 12, 7) }
  let(:ends_on) { first_day + 6 }

  def settle(name, strategy_key, rank:, values:, starts: first_day)
    agent = create(:arena_agent, name: name, strategy_key: strategy_key, horizon: "week")
    round = create(:arena_round, :settled, agent: agent, started_on: starts, ends_on: ends_on, rank: rank, starting_cash: 100_000)
    values.each { |day, value| create(:arena_snapshot, round: round, date: first_day + day, total_value: value) }
  end

  def chart = described_class.build(Arena::FinishedRound.find("week", ends_on))
  def lines = chart.data[:datasets].index_by { |line| line[:label] }

  def every_day(last) = (0..7).index_with(100_000).merge(7 => last)

  it "follows the winner, the best Claude agent and the monkey to the returns of the standings", :aggregate_failures do
    settle("Dog Catcher", "dog_of_week", rank: 1, values: every_day(110_000).merge(0 => 99_950))
    settle("Momentum Rider", "momentum_5d", rank: 2, values: every_day(105_000))
    settle("Claude Opus", "claude_opus", rank: 3, values: every_day(103_000))
    settle("Claude Haiku", "claude_haiku", rank: 4, values: every_day(102_000))
    settle("Random Monkey", "random_monkey", rank: 5, values: every_day(90_000))
    spy = create(:etf, symbol: "SPY")
    { 0 => 500, 7 => 510 }.each { |day, close| create(:stock_value, asset: spy, date: first_day + day, base_price: close) }

    expect(lines.transform_values { |line| line[:data].values_at(0, -1) })
      .to eq("Dog Catcher" => [-0.05, 10.0], "Claude Opus" => [0.0, 3.0], "Random Monkey" => [0.0, -10.0], "S&P 500 (SPY)" => [0.0, 2.0])
    expect(lines["Dog Catcher"]).to include(borderWidth: 3, borderColor: Arena::LineChart::WINNER_COLOR)
  end

  it "draws a Claude agent that won once, in its own colour" do
    settle("Claude Opus", "claude_opus", rank: 1, values: every_day(103_000))

    expect(chart.data[:datasets].pluck(:label, :borderColor)).to eq([["Claude Opus", Arena::LineChart.color_for("claude_opus")]])
  end

  it "leaves out an agent that joined late", :aggregate_failures do
    settle("Dog Catcher", "dog_of_week", rank: 1, values: every_day(110_000))
    settle("Claude Opus", "claude_opus", rank: 2, starts: first_day + 2, values: every_day(103_000).except(0, 1))

    expect(lines.keys).to eq(["Dog Catcher"])
    expect(chart).not_to be_claude
  end

  context "with a round from before the runs carried the right date" do
    let(:first_day) { Date.new(2026, 11, 9) }

    it "follows the S&P 500 from the first day, over the closes that the round traded at" do
      settle("Dog Catcher", "dog_of_week", rank: 1, values: every_day(110_000).except(0))
      spy = create(:etf, symbol: "SPY")
      { -1 => 500, 0 => 100, 6 => 510, 7 => 900 }.each { |day, close| create(:stock_value, asset: spy, date: first_day + day, base_price: close) }

      expect(lines["S&P 500 (SPY)"][:data].values_at(0, -1)).to eq([0.0, 2.0])
    end
  end

  it "says between which places an outage left the agents without a value" do
    allow(Arena::Outage).to receive(:longest_in).and_return(Arena::Outage.new(from: first_day + 2, to: first_day + 4))
    settle("Dog Catcher", "dog_of_week", rank: 1, values: every_day(110_000).except(2, 3, 4))

    expect(lines["Dog Catcher"]).to include(outage: [2, 4])
  end

  it "keeps the place of the days without a turn", :aggregate_failures do
    settle("Dog Catcher", "dog_of_week", rank: 1, values: every_day(110_000).except(3, 4))

    expect(chart.data[:labels].size).to eq(8)
    expect(lines["Dog Catcher"][:data].values_at(2, 3, 4, 5)).to eq([0.0, nil, nil, 0.0])
  end

  it "is absent from a round that closed late, that a latecomer won, or with too few days", :aggregate_failures do
    settle("Dog Catcher", "dog_of_week", rank: 1, values: every_day(110_000).merge(40 => 120_000))
    expect(chart).to be_nil

    Arena::Snapshot.where(date: first_day + 40).delete_all
    settle("Gold Bug", "momentum_5d", rank: 2, values: every_day(100_000))
    expect(chart).to be_present

    Arena::Round.find_by(rank: 1).update!(started_on: first_day + 1)
    expect(chart).to be_nil

    Arena::Round.find_by(rank: 1).update!(started_on: first_day)
    Arena::Snapshot.where(date: (first_day + 1)..(first_day + 4)).delete_all
    expect(chart).to be_nil
  end

  describe "the band of 1,000 monkeys" do
    before { settle("Dog Catcher", "dog_of_week", rank: 1, values: every_day(110_000)) }

    it "fills from the 5% line to the 95% one, under a dotted middle line, on the days they were valued", :aggregate_failures do
      create(:arena_monkey_band, started_on: first_day, ends_on: ends_on,
                                 lines: { first_day.iso8601 => [-0.1, -0.05, 0.0], (first_day + 7).iso8601 => [-3.0, 1.0, 4.5] })

      low, high, median = chart.data[:datasets].last(3)
      expect([low, high, median].map { |line| line[:data].values_at(0, 3, 7) }).to eq([[-0.1, nil, -3.0], [0.0, nil, 4.5], [-0.05, nil, 1.0]])
      expect(high).to include(fill: "-1", backgroundColor: Arena::LineChart::BAND_COLOR)
      expect([low, high].pluck(:name)).to eq([nil, nil])
      expect(median).to include(name: "Middle monkey", borderDash: [2, 3])
      expect(chart).to be_monkeys
    end

    it "is absent before the rounds were set against them" do
      expect(chart).not_to be_monkeys
    end
  end
end
