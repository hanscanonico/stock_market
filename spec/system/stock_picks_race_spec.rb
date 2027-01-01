# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock picks race" do
  include ActiveSupport::Testing::TimeHelpers

  let(:days) { %w[2027-01-04 2027-01-05 2027-01-06] }

  before do
    stub_race(year: 2027, symbols: %w[A B], members: %w[A B C D])
    stub_const("StockPicksRaces::RACES", StockPicksRaces::RACES.merge(2026 => []))
    stub_const("StockPicksRaces::RaceService::SECTOR_FUNDS", %w[XLE XLK])
    stub_const("StockPicksRaces::RaceService::MEMBERS", 2)
    stub_const("StockPicksRaces::Draws::SIZE", 2)
    stub_dogs_lists({ 2027 => { members: %w[A B C D], yields: { "C" => 4.0, "D" => 3.0 } } }, size: 2)
    { "A" => "Alpha Inc.", "B" => "Bravo Corp", "C" => "Charlie Co.", "D" => "Delta Ltd" }.each do |symbol, name|
      create(:stock, symbol: symbol, name: name)
    end
  end

  # [end of 2025, end of 2026, then each day of 2027]
  def seed(through:)
    { "A" => [100, 150, 154, 158, 165], "B" => [100, 80, 79, 77, 76], "C" => [100, 110, 111, 112, 113],
      "D" => [100, 90, 90, 88, 86], "SPY" => [300, 400, 402, 404, 408], "AGG" => [100, 100, 100, 101, 101],
      "XLE" => [100, 120, 121, 122, 123], "XLK" => [100, 95, 95, 96, 96] }.each do |symbol, (before, start, *closes)|
      bars = { "2025-12-31" => before, "2026-12-31" => start }.merge(days.zip(closes).to_h).select { |day, _| day <= through }
      seed_dog(symbol, bars, factory: %w[A B C D].include?(symbol) ? :stock : :etf)
    end
  end

  def rows
    all(".race-ranking tbody tr").map do |row|
      row.all("td, th").map { |cell| (cell.first("summary", minimum: 0) || cell).text.squish }.join(" | ")
    end
  end

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and ranks every line after a few sessions", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 7, 12))
      seed(through: "2027-01-06")
      visit "/market-statistics"
      within("main") { click_link "Stock picks race" }

      expect(page).to have_css("h1", text: "The 2027 stock picks race Not our picks and not advice")
      expect(page).to have_css(".race-answer", text: "After 3 sessions, to the close of Jan 6, 2027: Pub +2.5% and S&P 500 (SPY) +2.0%.")
      expect(page).to have_css(".race-answer", text: /One year is mostly luck: 90% of those random lists stand between/)
      expect(rows.map { it.split(" | ").first(3).join(" | ") })
        .to eq(["1 | The S&P 500's ten best of 2026 | +6.4%", "2 | Pub | +2.5%", "3 | The best sector of 2026 (XLE) | +2.5%",
                "4 | S&P 500 (SPY) | +2.0%", "5 | 60% stocks, 40% bonds | +1.6%", "6 | The worst sector of 2026 (XLK) | +1.1%",
                "7 | Dogs of the Dow | −0.9%", "8 | The S&P 500's ten worst of 2026 | −4.7%"])
      expect(page).to have_text("Published on Dec 10, 2026 by Ann Writer, Pub.")
      expect(page).to have_link("The article", href: "https://example.com/picks")
      expect(page).to have_text("Of the eleven sector funds of the S&P 500, the one that did best in 2026: energy.")
    end

    it "opens a line on its stocks, best first" do
      travel_to(Time.utc(2027, 1, 7, 12))
      seed(through: "2027-01-06")
      visit "/stock-picks-race"

      expect(find(".race-ranking details", text: "Pub").all("li", visible: :all).map { it.text(:all).squish })
        .to eq(["Alpha Inc. +10.0%", "Bravo Corp −5.0%"])
    end

    it "says on New Year's Day that nothing is ranked yet, and shows who runs", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(through: "2026-12-31")
      visit "/stock-picks-race"

      expect(page).to have_text("The race starts with the first session of 2027, on January 4, 2027.")
      expect(page).to have_no_css(".race-ranking")
      expect(all("main h2").map(&:text)).to eq(["Who runs", "How it is counted", "Other years", "See also"])
      expect(page).to have_text("The rules picked at the close of Dec 31, 2026.")
      expect(page).to have_text("Alpha Inc. (A), Bravo Corp (B)")
    end

    it "speaks French" do
      travel_to(Time.utc(2027, 1, 7, 12))
      seed(through: "2027-01-06")
      visit "/fr/stock-picks-race"

      expect(page).to have_css("h1", text: "La course des sélections d'actions 2027 Ni nos choix, ni un conseil")
    end

    it "keeps an address for each year" do
      visit "/stock-picks-race/2031"

      expect(page).to have_http_status(:not_found)
    end
  end

  context "with JavaScript", :js do
    it "draws the published lists and the S&P 500 first, and the others on demand" do
      travel_to(Time.utc(2027, 1, 7, 12))
      seed(through: "2027-01-06")
      visit "/stock-picks-race"

      expect(page).to have_css(".arena-chart canvas")
      datasets = <<~JS
        window.Chart?.getChart(document.querySelector(".arena-chart canvas"))?.data.datasets.map((set) => [set.label, !!set.hidden]) ?? []
      JS
      eventually(include(["Pub", false], ["S&P 500 (SPY)", false], ["Dogs of the Dow", true])) { page.evaluate_script(datasets) }
    end
  end
end
