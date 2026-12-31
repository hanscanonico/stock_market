# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ShortlistChoices do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:agents) { %w[claude_opus claude_sonnet].index_with { |key| create(:arena_agent, strategy_key: key) } }
  let(:choices) { described_class.build(agent_ids: agents.values.map(&:id)) }
  let(:candidates) do
    [offered("NVDA", "Momentum Rider", "Breakout Hunter"), offered("PL", "Dog Catcher"), offered("KO", "All Weather")]
  end

  def rule(key) = choices.rules.find { |each| each.key == key }

  before do
    stub_const("#{described_class}::ENOUGH_DECISIONS", 2)
    decide(agents["claude_opus"], on: monday, model: "claude-opus-5-6", candidates: candidates, picks: %w[NVDA PL])
    decide(agents["claude_opus"], on: monday + 1, model: "claude-opus-5-6", candidates: candidates, picks: %w[NVDA])
    decide(agents["claude_opus"], on: monday - 7, candidates: candidates, picks: %w[KO])
    decide(agents["claude_sonnet"], on: monday, model: "claude-sonnet-5-5", candidates: candidates, picks: %w[KO PL])
    decide(agents["claude_sonnet"], on: monday + 1, model: "claude-sonnet-5-5", candidates: candidates, picks: [])
    decide(agents["claude_sonnet"], on: monday + 2, model: "claude-sonnet-5-6", candidates: candidates, picks: %w[PL])
  end

  it "orders the versions by model, then by version" do
    expect(choices.models).to eq(%w[claude-sonnet-5-5 claude-sonnet-5-6 claude-opus-5-5 claude-opus-5-6])
  end

  it "gives each rule's share of a version's new choices, and none under the threshold", :aggregate_failures do
    expect(rule(:momentum_5d).shares)
      .to eq("claude-sonnet-5-5" => 0.0, "claude-sonnet-5-6" => nil, "claude-opus-5-5" => nil, "claude-opus-5-6" => 200.0 / 3)
    expect(rule(:dog_of_week).shares).to include("claude-sonnet-5-5" => 50.0, "claude-opus-5-6" => 100.0 / 3)
  end

  it "gives each version with enough decisions its shares from the rising and falling rules", :aggregate_failures do
    expect(choices.ready_versions).to eq(
      [described_class::Version.new(model: "claude-sonnet-5-5", chosen: 2, rising_pct: 0.0, falling_pct: 50.0),
       described_class::Version.new(model: "claude-opus-5-6", chosen: 3, rising_pct: 200.0 / 3, falling_pct: 100.0 / 3)]
    )
    expect(choices.too_new).to eq(["claude-sonnet-5-6"])
    expect(choices.too_new_since).to eq(monday + 2)
  end

  it "orders versions by their numbers, not by their last digit" do
    decide(agents["claude_opus"], on: monday - 14, model: "claude-opus-4-9", candidates: candidates, picks: [])

    expect(choices.models.last(3)).to eq(%w[claude-opus-4-9 claude-opus-5-5 claude-opus-5-6])
  end

  it "dates the versions too new to tell from the first of them to begin, with none to speak for", :aggregate_failures do
    stub_const("#{described_class}::ENOUGH_DECISIONS", 3)

    expect(choices.too_new).to eq(%w[claude-sonnet-5-6 claude-opus-5-6])
    expect(choices.too_new_since).to eq(monday)
    expect(choices.any_enough?).to be(false)
  end

  it "speaks for a version with enough decisions" do
    expect(choices.any_enough?).to be(true)
  end

  it "puts the rules whose names were chosen most first" do
    expect(choices.rules.map(&:key).first(4)).to eq(%i[dog_of_week momentum_5d bollinger_breakout all_weather])
  end

  it "adds up the biggest losers over every version" do
    expect(choices).to have_attributes(since: monday - 7, losers_offered: 6, losers_chosen: 3)
  end

  it "gives each rule what its own names did next, and counts the cases paid out or left out", :aggregate_failures do
    spy = create(:etf, symbol: "SPY")
    [[spy, 100, 99], [Asset.find_by!(symbol: "PL"), 10, 12]].each do |asset, first, last|
      create(:stock_value, asset: asset, date: monday - 7, base_price: first)
      create(:stock_value, asset: asset, date: monday + 21, base_price: last)
    end
    create(:stock_value, asset: Asset.find_by!(symbol: "KO"), date: monday - 7, base_price: 60)

    expect(choices.measured_rules.map { |rule| [rule.key, rule.outcome.cases, rule.outcome.beat] })
      .to eq([[:dog_of_week, 1, 1]])
    expect(choices).to have_attributes(paid_out: 0, left_out: 1)
  end
end
