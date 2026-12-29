# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::AiChart do
  let(:today) { Date.new(2026, 12, 11) }

  def record(strategy_key, name, from:, values:)
    agent = create(:arena_agent, strategy_key: strategy_key, name: name)
    round = create(:arena_round, agent: agent, started_on: from)
    values.each_with_index { |value, day| create(:arena_snapshot, round: round, date: from + day, total_value: value) }
  end

  it "rebases every line on the first day they all have a value" do
    record("claude_opus", "Claude Opus (Week)", from: today - 4, values: [100_000, 101_000, 102_000, 103_000, 104_000])
    record("random_monkey", "Random Monkey (Week)", from: today - 6, values: [80_000, 90_000, 50_000, 49_000, 48_000, 47_000, 45_000])
    spy = create(:etf, symbol: "SPY")
    create(:stock_value, asset: spy, date: today - 4, base_price: 500)
    create(:stock_value, asset: spy, date: today, base_price: 510)

    chart = described_class.build(horizon: "week", on: today)
    lines = chart.data[:datasets].to_h { |line| [line[:label], line[:data].values_at(0, -1)] }

    aggregate_failures do
      expect(chart.since).to eq(today - 4)
      expect(lines).to eq("Claude Opus" => [0.0, 4.0], "Random Monkey" => [0.0, -10.0], "S&P 500 (SPY)" => [0.0, 2.0])
      expect(chart.data[:datasets].pluck(:name)).to eq(["Claude Opus", "Random Monkey", "S&P 500"])
    end
  end

  it "counts the Claude agents that end above the S&P 500, and those that end below the random one" do
    { "claude_opus" => 103_000, "claude_sonnet" => 101_000, "claude_haiku" => 98_000, "random_monkey" => 99_000 }.each do |key, last|
      record(key, key, from: today - 4, values: [100_000, 100_000, 100_000, 100_000, last])
    end
    spy = create(:etf, symbol: "SPY")
    create(:stock_value, asset: spy, date: today - 4, base_price: 500)
    create(:stock_value, asset: spy, date: today, base_price: 510)

    expect(described_class.build(horizon: "week", on: today)).to have_attributes(models: 3, ahead: 1, behind_random: 1)
  end

  it "draws and counts every agent, also two that follow one strategy", :aggregate_failures do
    record("claude_opus", "Claude Opus (Week)", from: today - 4, values: [100_000] * 5)
    record("claude_opus", "Claude Opus, again (Week)", from: today - 4, values: [100_000, 100_000, 100_000, 100_000, 90_000])
    record("random_monkey", "Random Monkey (Week)", from: today - 4, values: [100_000, 100_000, 100_000, 100_000, 95_000])

    chart = described_class.build(horizon: "week", on: today)

    expect(chart).to have_attributes(models: 2, behind_random: 1)
    expect(chart.data[:datasets].pluck(:name)).to eq(["Claude Opus", "Claude Opus", "Random Monkey"])
  end

  it "counts none of them against a line that isn't there" do
    record("claude_opus", "Claude Opus (Week)", from: today - 4, values: [100_000] * 5)

    expect(described_class.build(horizon: "week", on: today)).to have_attributes(models: 1, ahead: nil, behind_random: nil)
  end

  it "follows the S&P 500 over the closes that early runs traded at" do
    friday = Date.new(2026, 11, 20)
    record("claude_opus", "Claude Opus (Week)", from: friday, values: [100_000] * 5)
    record("random_monkey", "Random Monkey (Week)", from: friday, values: [100_000] * 5)
    spy = create(:etf, symbol: "SPY")
    { -1 => 100, 0 => 200, 4 => 110 }.each { |day, close| create(:stock_value, asset: spy, date: friday + day, base_price: close) }

    index = described_class.build(horizon: "week", on: friday + 4).data[:datasets].last

    expect(index[:data].values_at(0, -1)).to eq([0.0, 10.0])
  end

  it "waits for a day no agent missed before drawing" do
    record("claude_opus", "Claude Opus (Week)", from: today - 5, values: [100_000] * 6)
    record("random_monkey", "Random Monkey (Week)", from: today - 8, values: [100_000] * 9)
    Arena::Snapshot.joins(round: :agent).find_by!(date: today - 5, arena_agents: { strategy_key: "random_monkey" }).destroy!

    chart = described_class.build(horizon: "week", on: today)

    expect(chart.since).to eq(today - 4)
    expect(chart.data[:datasets].flat_map { |line| line[:data].first }).to all(eq(0.0))
  end

  it "leaves out users' own agents" do
    record("claude_opus", "Claude Opus (Week)", from: today - 4, values: [100_000] * 5)
    create(:arena_agent, :owned, strategy_key: "random_monkey", name: "My monkey")

    expect(described_class.build(horizon: "week", on: today).data[:datasets].pluck(:label)).to eq(["Claude Opus"])
  end

  it "is absent until the agents share five days" do
    record("claude_opus", "Claude Opus (Week)", from: today - 3, values: [100_000] * 4)

    expect(described_class.build(horizon: "week", on: today)).to be_nil
  end

  it "is absent from a board without an AI agent" do
    record("random_monkey", "Random Monkey (Week)", from: today - 9, values: [100_000] * 10)

    expect(described_class.build(horizon: "week", on: today)).to be_nil
  end
end
