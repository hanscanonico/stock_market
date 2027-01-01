# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Super Bowl indicator" do
  include ActiveSupport::Testing::TimeHelpers

  # NFC teams won in 2022, 2025 and 2026, and AFC teams in 2009, 2023 and 2024.
  let(:closes) do
    { "2008-12-31" => 90, "2009-12-31" => 99,
      "2021-12-31" => 100, "2022-12-30" => 120, "2023-12-29" => 108, "2024-12-31" => 129.6, "2025-12-31" => 123.12, "2026-12-01" => 135.432 }
  end

  def seed(closes)
    seed_asset_values(create(:index, symbol: "^GSPC"), closes.keys.map { |day| Date.parse(day) }) { |_date, i| { close: closes.values[i] } }
  end

  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      travel_to(Date.new(2026, 12, 2))
    end

    it "opens from the list of statistics and checks the rule on every year", :aggregate_failures do
      seed(closes)
      visit "/market-statistics"
      within("main") { click_link "Super Bowl indicator" }

      expect(page).to have_text("The rule was right in 2 of 5 full years. Saying “stocks will rise” every year would have been right in 3.")
      expect(all("h2").first(2).map(&:text)).to eq(["The S&P 500 in 2026", "The S&P 500 in the years that each conference won"])
      expect(first("h2 + p").text).to eq("In 2026, the Seattle Seahawks won for the NFC, so the rule called for a rise.")
      expect(first("h2 ~ [id^=study_now_]").text.squish).to eq("The S&P 500 is at +10.0% for 2026, at the close of Dec 1, 2026.")
      expect(page).to have_text("The next Super Bowl is on Feb 14, 2027.").and have_text("that version was right in 3 of 5.")
      expect(page).to have_text("Nothing links a football game to stock prices.").and have_text("Each change runs from")
      expect(rows(0)).to eq(["NFC won | 2 | 50% | +7.5%", "AFC won | 3 | 67% | +6.7%", "Any year | 5 | 60% | +7.0%"])
      expect(rows(1).first(6)).to eq(["2026 | Seattle Seahawks NFC | +10.0% to Dec 1, 2026 | —", "2025 | Philadelphia Eagles NFC | −5.0% | wrong",
                                      "2024 | Kansas City Chiefs AFC | +20.0% | wrong", "2023 | Kansas City Chiefs AFC | −10.0% | right",
                                      "2022 | Los Angeles Rams NFC | +20.0% | right", "2021 | Tampa Bay Buccaneers NFC | — | —"])
      expect(rows(1).last).to start_with("1967 | Green Bay Packers NFC |")
      within(all("table")[1]) do
        expect(page).to have_css(".article-up", text: "+20.0%", count: 2).and have_css(".article-down", text: "−5.0%", count: 1)
      end
    end

    it "draws the years of each conference, from the best to the worst", :aggregate_failures do
      seed(closes)
      visit "/super-bowl-indicator"

      chart = find("figure", text: "The S&P 500 in those years, from the best to the worst")
      expect(JSON.parse(chart["data-chart-reading-points-value"]).map { |_, _, (text)| text })
        .to eq(["2022 · Los Angeles Rams · NFC · +20.0%", "2025 · Philadelphia Eagles · NFC · −5.0%", "2024 · Kansas City Chiefs · AFC · +20.0%",
                "2009 · Pittsburgh Steelers · AFC · +10.0%", "2023 · Kansas City Chiefs · AFC · −10.0%"])
      expect(chart.find(".small-chart-names", visible: :all).text(:all).squish).to eq("NFC won AFC won")
    end

    it "sets the last twenty full years apart in a long history" do
      seed((1966..2025).index_by { |year| "#{year}-12-31" })
      visit "/super-bowl-indicator"

      expect(page).to have_text("Over the last 20 full years, the rule was right in 9, and “stocks will rise” in 20.")
    end

    it "says in French what a falling year has done so far", :aggregate_failures do
      seed(closes.merge("2026-12-01" => 98.496))
      visit "/fr/super-bowl-indicator"

      expect(page).to have_text("La règle a eu raison 2 années complètes sur 5.")
      expect(page).to have_text("la règle annonçait donc une hausse.")
      expect(page).to have_text("Le S&P 500 affiche −20,0 % en 2026, à la clôture du 1er décembre 2026.", normalize_ws: true)
      expect(rows(1).second).to eq("2025 | Philadelphia Eagles NFC | −5,0 % | tort")
    end

    it "says that the rule called for a fall in a year that rises after an AFC win" do
      travel_to(Date.new(2024, 12, 2))
      seed(closes.select { |day, _close| day < "2024" }.merge("2024-11-29" => 129.6))
      visit "/super-bowl-indicator"

      expect(page).to have_text("In 2024, the Kansas City Chiefs won for the AFC, so the rule called for a fall.")
      expect(page).to have_text("The S&P 500 is at +20.0% for 2024, at the close of Nov 29, 2024.")
    end

    it "explains itself before the first prices arrive" do
      visit "/super-bowl-indicator"

      expect(page).to have_text("No closing prices yet.").and have_no_css("table")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows the whole tables, in both languages", :aggregate_failures do
      seed(closes)
      emulate_width(320)

      ["/super-bowl-indicator", "/fr/super-bowl-indicator"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 2)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
