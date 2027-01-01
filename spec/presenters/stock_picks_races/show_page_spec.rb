# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockPicksRaces::ShowPage do
  include ActiveSupport::Testing::TimeHelpers

  subject(:page) { described_class.build(year: 2027) }

  let(:days) { %w[2027-01-04 2027-01-05 2027-01-06] }

  before do
    travel_to(Time.utc(2027, 1, 7, 12))
    stub_race(year: 2027, symbols: %w[A B], members: %w[A B C D])
    stub_dogs_lists({ 2027 => { members: %w[A B C D], yields: { "C" => 4.0, "D" => 3.0 } } }, size: 2)
    { "A" => [100, 104, 108, 110], "B" => [50, 49, 47, 46], "C" => [20, 21, 22, 23], "D" => [40, 40, 38, 36],
      "SPY" => [400, 402, 404, 408], "DIA" => [300, 301, 302, 303] }.each do |symbol, (start, *closes)|
      bars = { "2025-12-31" => start, "2026-12-30" => start, "2026-12-31" => start }.merge(days.zip(closes).to_h)
      seed_dog(symbol, bars, factory: %w[SPY DIA].include?(symbol) ? :etf : :stock)
    end
  end

  it "gives the Dogs the figure of their own page" do
    dogs_page = DogsOfTheDow::IndexPage.build.years.find { it.year == 2027 }

    expect(page.lines.find { it.kind == :dogs }.change).to eq(dogs_page.average)
  end

  context "with Claude's year-long agent in its round of 2027" do
    let(:agent) { create(:arena_agent, strategy_key: "claude_opus", horizon: "year", slug: "claude-opus-year") }

    before do
      round = create(:arena_round, agent: agent, started_on: Date.new(2027, 1, 1), ends_on: Date.new(2027, 12, 31))
      { "2027-01-04" => 100_500, "2027-01-05" => 99_000, "2027-01-06" => 101_234.56 }.each do |day, value|
        create(:arena_snapshot, round: round, date: Date.parse(day), total_value: value)
      end
    end

    it "gives it the figure of its own page", :aggregate_failures do
      claude = page.lines.find { it.kind == :claude }

      expect(page).to have_attributes(claude?: true, claude_valued_on: Date.new(2027, 1, 6))
      expect(page.line_name(claude)).to eq(Arena::StrategyRegistry.label_for("claude_opus"))
      expect(page.chart.dig(:data, :datasets).find { it[:label] == page.line_name(claude) })
        .to include(borderColor: Arena::LineChart::STRATEGY_COLORS["claude_opus"], borderDash: [2, 3], hidden: true)

      expect(claude.change).to eq(Arena::AgentPage.new(agent: agent).current_return.to_f)
      expect(claude.change.round(4)).to eq(1.2346)
      expect(claude.points.map { it&.round(2) }).to eq([0.5, -1.0, 1.23])
    end

    it "has no point for a day before its first turn" do
      Arena::Snapshot.where(date: Date.new(2027, 1, 4)).delete_all

      expect(page.lines.find { it.kind == :claude }.points.map { it&.round(2) }).to eq([nil, -1.0, 1.23])
    end

    it "takes the year's round even if it opened after New Year's Day" do
      Arena::Round.update_all(started_on: Date.new(2027, 1, 4))

      expect(page.lines.map(&:kind)).to include(:claude)
    end

    it "leaves out a round that ends with the year but opened after its first week" do
      Arena::Round.update_all(started_on: Date.new(2027, 10, 28))

      expect(page.lines.map(&:kind)).not_to include(:claude)
    end

    it "leaves out an agent's round of another year" do
      Arena::Round.update_all(started_on: Date.new(2026, 1, 2), ends_on: Date.new(2026, 12, 31))

      expect(page.lines.map(&:kind)).not_to include(:claude)
    end
  end

  it "ranks every line, the S&P 500 too, best first", :aggregate_failures do
    expect(page.ranking.map { [it.place, page.line_name(it.line), it.change&.round(2)] })
      .to eq([[1, "Dogs of the Dow", 2.5], [2, "S&P 500 (SPY)", 2.0], [3, "The S&P 500's ten best of 2026", 1.75],
              [4, "The S&P 500's ten worst of 2026", 1.75], [5, "Pub", 1.0], [6, "60% stocks, 40% bonds", nil]])
    expect(page.headline.map { it.line.key }).to eq(%w[sp500 pub_2027])
    expect(page.leader.line.key).to eq("pub_2027")
    expect(page.ranking.find { it.line.key == "sp500" }.change.round(2)).to eq(2.0)
    expect(page.ranking.find { it.line.key == "pub_2027" }.gap.round(2)).to eq(-1.0)
  end

  it "draws the published lists first, the S&P 500 dashed last, and hides the others until asked", :aggregate_failures do
    datasets = page.chart.dig(:data, :datasets)

    expect(datasets.map { [it[:label], it[:hidden] || false] })
      .to eq([["Pub", false], ["Dogs of the Dow", true], ["The S&P 500's ten best of 2026", true],
              ["The S&P 500's ten worst of 2026", true], ["S&P 500 (SPY)", false]])
    expect(datasets.last).to include(Charts::OptionsBuilderService::REFERENCE_LINE)
    expect(datasets[1]).to include(described_class::RULE_LINE)
    expect(datasets.first).not_to have_key(:borderDash)
    expect(page.chart.dig(:data, :labels)).to eq(days)
  end

  it "names a list an AI chose after the AI and who asked it" do
    list = StockPicksRaces::LISTS.fetch("pub_2027").with(chosen_by: "ChatGPT")

    expect(page.list_name(list)).to eq("ChatGPT, asked by Pub")
  end

  context "before the race has begun" do
    before { travel_to(Time.utc(2027, 1, 1, 12)) }

    context "when the rules picked their stocks" do
      it "says" do
        Assets::Value.where(date: Date.new(2027, 1, 1)..).delete_all
        Asset.find_each(&:refresh_price_cache!)

        expect(described_class.build(year: 2027).ranked_note).to eq([:ranked_on, { date: Date.new(2026, 12, 31) }])
      end
    end

    it "says the rules may still change while the year before is not over" do
      travel_to(Time.utc(2026, 12, 31, 18))
      Assets::Value.where(date: Date.new(2026, 12, 31)..).delete_all
      Asset.find_each(&:refresh_price_cache!)

      expect(described_class.build(year: 2027).ranked_note)
        .to eq([:provisional, { previous: 2026, date: Date.new(2026, 12, 30) }])
    end
  end

  it "names the first session of the year, before the race has begun" do
    travel_to(Time.utc(2027, 1, 1, 12))
    Assets::Value.where(date: Date.new(2027, 1, 1)..).delete_all
    Asset.find_each(&:refresh_price_cache!)

    expect(described_class.build(year: 2027)).to have_attributes(begun?: false, first_session: Date.new(2027, 1, 4))
  end
end
