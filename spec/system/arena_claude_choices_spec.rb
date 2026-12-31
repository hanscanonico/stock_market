# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Where Claude's choices come from" do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", name: "Claude Opus") }
  let(:haiku) { create(:arena_agent, strategy_key: "claude_haiku", name: "Claude Haiku") }
  let(:risers) { %w[AMD AVGO NVDA PLTR TSLA] }
  let(:candidates) do
    [*risers.map { |symbol| offered(symbol, "Momentum Rider") }, offered("PL", "Dog Catcher"),
     offered("RBLX", "Momentum Rider", held: true)]
  end

  def decide_on(days)
    days.each do |day|
      decide(opus, on: monday + day, candidates: candidates, picks: ["RBLX", *risers.first(4)])
      decide(haiku, on: monday + day, model: "claude-haiku-5-5", candidates: candidates, picks: risers)
    end
  end

  def shares = all("#choice-shares tbody tr").map { |row| row.text.squish }

  before { stub_const("Arena::ShortlistChoices::ENOUGH_DECISIONS", 5) }

  context "with enough decisions" do
    before do
      decide_on(0..4)
      decide(opus, on: monday + 7, model: "claude-opus-5-6", candidates: candidates, picks: %w[PL])
      spy = create(:etf, symbol: "SPY")
      [[spy, 100, 98], [Asset.find_by!(symbol: "AMD"), 50, 60], [Asset.find_by!(symbol: "PL"), 20, 19]].each do |asset, first, last|
        create(:stock_value, asset: asset, date: monday, base_price: first)
        create(:stock_value, asset: asset, date: monday + 28, base_price: last)
      end
    end

    it "says where each version's new choices came from, leaving out the names already held", :aggregate_failures do
      visit "/alpha-arena/claude"

      within("#choices") do
        expect(find_by_id("choices-summary").text).to eq(
          "Claude mostly picks what is already rising. For each version with enough decisions, 100% of its new " \
          "choices came from the two rules that look for rising prices, and 0% from the two that look for falling " \
          "ones. Opus 5.6, playing since Nov 9, 2026, is too new to tell. In all, the models were offered one of the " \
          "week's biggest losers 11 times, and chose one."
        )
        expect(all("#choice-shares thead th").map(&:text)).to eq(["Rule", "Haiku 5.5", "Opus 5.5", "Opus 5.6"])
        expect(shares.first(2)).to eq(["Momentum Rider Rose the most over the last five sessions 100% 100% —",
                                       "Dog Catcher Fell the most over the last five sessions 0% 0% —"])
        expect(find_by_id("choice-shares").find("tfoot").text.squish).to eq("New choices 25 20 1")
        expect(all("#choice-outcomes tbody tr").map { |row| row.text.squish })
          .to eq(["Momentum Rider 1 100% +20.00% -2.00%", "Dog Catcher 1 0% -5.00% -2.00%"])
      end
    end

    it "speaks French" do
      visit "/fr/alpha-arena/claude"

      expect(find_by_id("choices-summary").text).to include(
        "Opus 5.6, en lice depuis le 9 novembre 2026, est trop récent pour en juger."
      ).and include("se sont vu proposer 11 fois l'une des plus fortes baisses de la semaine, et en ont choisi une.")
    end
  end

  context "with too few decisions to say" do
    before { decide_on(0..1) }

    it "says so, without the table", :aggregate_failures do
      visit "/alpha-arena/claude"

      expect(find_by_id("choices-summary").text).to eq(
        "Since Nov 2, 2026, no version has made 5 decisions yet: too early to say where its choices come from. " \
        "In all, the models were offered one of the week's biggest losers 4 times, and chose none."
      )
      expect(page).to have_no_css("#choice-shares")
    end
  end

  it "stays away while no model has decided" do
    visit "/alpha-arena/claude"

    expect(page).to have_css("h1").and have_no_css("#choices")
  end

  context "on a phone 320 pixels wide", :js do
    before do
      decide_on(0..4)
      accept_cookie_consent
    end

    after { clear_emulated_width }

    it "fits the page in French" do
      emulate_width(320)
      visit "/fr/alpha-arena/claude"

      expect(page).to have_css("#choice-shares")
      expect(page_overflow).to eq(0)
    end
  end
end
