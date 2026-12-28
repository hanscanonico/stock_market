# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Days of 1%, 2% or more" do
  # Each year is a list of daily changes, in percent, on the sessions that follow January 1.
  def seed(symbol, years)
    close = 100.0
    closes = years.flat_map do |year, changes|
      sessions = (Date.new(year, 1, 2)..).lazy.select(&:on_weekday?).first(changes.size)
      sessions.zip(changes.map { |change| close *= 1 + (change / 100.0) })
    end.to_h
    seed_asset_values(create(:index, symbol: symbol), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def full_year(*changes) = changes + Array.new(250 - changes.size, 0.1)

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  def summaries = all("h2 ~ ul:has(+ .small-chart)").first(all("h2 a").size).map { |list| list.all("li").map { |item| item.text.squish } }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      seed("^GSPC", 2022 => full_year(1.5, 2.5, -2.5, -5.5), 2023 => full_year(1.5, 2.5, 3.5, -2.5), 2024 => full_year(1.5),
                    2025 => full_year, 2026 => [-1.5, 2.5])
    end

    it "sets this year against an average one, then gives how often and each year", :aggregate_failures do
      visit "/best-and-worst-days"
      click_link "Days of 1%, 2% or more", match: :first

      expect(page).to have_current_path("/big-daily-moves")
      expect(summaries).to eq([["1% or more in 2026, up to Jan 5, 2026: 2 days. An average year has 2.",
                                "2% or more in 2026, up to Jan 5, 2026: 1 day. An average year has 1.",
                                "Most days of 2% or more in a year: 3, in 2023. Fewest: 0, last seen in 2025."]])
      expect(rows("S&P 500: how often such days come")).to eq(
        ["1% or more | 6 | 4 | 1 in 100", "2% or more | 4 | 3 | 1 in 143", "3% or more | 1 | 1 | 1 in 501",
         "4% or more | 0 | 1 | 1 in 1,001", "5% or more | 0 | 1 | 1 in 1,001"]
      )
      expect(rows("S&P 500: number of days in each year")).to eq(
        ["2026 | 2 1 ↑ 1 ↓ | 1 1 ↑ 0 ↓ | 0", "2025 | 0 | 0 | 0", "2024 | 1 1 ↑ 0 ↓ | 0 | 0",
         "2023 | 4 3 ↑ 1 ↓ | 3 2 ↑ 1 ↓ | 1 1 ↑ 0 ↓", "2022 | 3 1 ↑ 2 ↓ | 3 1 ↑ 2 ↓ | 1 0 ↑ 1 ↓"]
      )
    end

    it "draws the days of 2% or more of each year", :aggregate_failures do
      visit "/big-daily-moves"

      expect(small_chart).to eq(
        label: "S&P 500: number of days of 2% or more in each year since 2022, the rises above the line and the falls below it",
        legend: ["2026", "1 rise", "no falls"], scale: %w[2 1 0 1 2], names: ["2025"],
        readings: [["2022", "1 rise", "2 falls"], ["2023", "2 rises", "1 fall"], ["2024", "no rises", "no falls"],
                   ["2025", "no rises", "no falls"], ["2026", "1 rise", "no falls"]]
      )
    end

    it "opens from the list of statistics on the CAC 40 in French, without an average before a full year", :aggregate_failures do
      seed("^FCHI", 2025 => full_year(1.5), 2026 => [1.5])
      visit "/fr/market-statistics"
      within("main") { click_link "Séances de 1\u00A0%, 2\u00A0% ou plus" }

      expect(all("h2").first(2).map(&:text)).to eq(["CAC 40", "S&P 500"])
      expect(summaries.first).to eq(["1 % ou plus en 2026, au 2 janvier 2026 : 1 séance.", "2 % ou plus en 2026, au 2 janvier 2026 : aucune séance."])
      expect(rows("CAC 40\u00a0: fréquence de ces séances").last).to eq("5 % ou plus | 0 | 0 | —")
      expect(rows("S&P 500\u00a0: fréquence de ces séances").last).to eq("5 % ou plus | 0 | 1 | 1 sur 1 001")
      expect(page).to have_link(href: "/fr/biggest-stock-moves", count: 2)
    end
  end

  context "before the first prices arrive" do
    before { driven_by(:rack_test) }

    it "explains itself" do
      visit "/big-daily-moves"

      expect(page).to have_css("h1", text: "How often the S&P 500 and the CAC 40 move").and have_no_css("table")
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      busy = [1.5, -1.5] * 60
      seed("^FCHI", 2025 => busy, 2026 => busy.map { |change| change * 3 })
      emulate_width(320)
      visit "/fr/big-daily-moves"

      expect(page).to have_css(".period-table-container", count: 2)
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
