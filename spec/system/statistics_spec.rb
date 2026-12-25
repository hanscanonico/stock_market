# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Key figures of the indexes" do
  # The last closes of 2024-12 to 2026-11, then two days of a month in progress. The official closes of the CAC 40 are above 3,000.
  def seed(symbol, scale: 1)
    month_ends = (0..23).map { |months| Date.new(2024, 12, 31) >> months }.map(&:end_of_month)
    dates = [*month_ends, Date.new(2026, 12, 1), Date.new(2026, 12, 2)]
    closes = dates.zip([80, *([100] * 12), 110, 120, 90, *([95] * 8), 96, 101]).to_h
    index = create(:index, symbol: symbol, current_price: 101 * scale, current_price_date: Date.new(2026, 12, 2))
    seed_asset_values(index, closes.keys) { |date, _i| { open: closes[date] * scale, close: closes[date] * scale } }
  end

  def rows(caption)
    within(:xpath, "//h2[text()='#{caption}']/following-sibling::div[1]") do
      all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }
    end
  end

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      seed("^GSPC")
    end

    it "opens from the footer with the state of the index, then its history", :aggregate_failures do
      visit "/"
      within("footer") { click_link "Key figures of the indexes" }

      expect(page).to have_current_path("/index-statistics")
      expect(rows("Where they stand")).to eq(
        ["From the record close | −15.8% Feb 28, 2026", "Run in progress, in days | 2 rises +6.3%",
         "Since the start of the year | +1.0% 2026"]
      )
      expect(rows("In their history")).to eq(
        ["Volatility over a year | —", "Falls of 20% or more | 1 since 2024", "10-year periods that gained, with dividends | —",
         "Worst and best | since 2024", "Worst day | −25.0% Mar 31, 2026", "Best day | +25.0% Jan 31, 2025",
         "Worst month | −25.0% Mar 2026", "Best month | +25.0% Jan 2025", "Worst year | —", "Best year | +25.0% 2025",
         "Longest runs | since 2024", "Days of falls in a row | 1 day Mar 31, 2026", "Days of rises in a row | 2 days Dec 2, 2026",
         "Average by month | since 2025", "Weakest month | March −12.5%", "Strongest month | January +17.5%"]
      )
    end

    it "leads from each figure to the page with the detail", :aggregate_failures do
      visit "/index-statistics"
      links = all("tbody th a").pluck(:href)

      expect(links.uniq).to eq(%w[/record-highs /winning-and-losing-streaks /markets /most-volatile-stocks /bear-markets
                                  /holding-periods /best-and-worst-days /returns-by-month])
    end

    it "puts the CAC 40 first in French", :aggregate_failures do
      seed("^FCHI", scale: 100)
      visit "/fr/index-statistics"

      expect(first("thead").all("th").map { |cell| cell.text.squish }).to eq(["Chiffre", "CAC 40 2 déc. 2026", "S&P 500 2 déc. 2026"])
      expect(rows("Où ils en sont").first(2)).to eq(["Écart avec le record | −15,8 % 28 févr. 2026 | −15,8 % 28 févr. 2026",
                                                     "Série en cours, en séances | 2 hausses +6,3 % | 2 hausses +6,3 %"])
    end

    it "gives the volatility and the 10-year periods once there are enough prices", :aggregate_failures do
      days = (Date.new(2025, 12, 4)..Date.new(2026, 12, 2)).select(&:on_weekday?)
      seed_asset_values(create(:index, symbol: "^FCHI", current_price: 120, current_price_date: days.last), days) do |date, i|
        { open: 100, close: (120 if date == days.last) || (i.even? ? 100 : 101) }
      end
      visit "/fr/index-statistics"

      expect(rows("Dans leur histoire")).to include("Volatilité sur un an | 23,9 % | —", "Périodes de 10 ans gagnantes, dividendes compris | 89 % depuis 1988 | —")
    end
  end

  context "with a year that ended on falls, read before the next one opens" do
    include ActiveSupport::Testing::TimeHelpers

    before { driven_by(:rack_test) }

    it "counts the falls and names the finished year" do
      travel_to(Time.utc(2027, 1, 2, 9))
      closes = { Date.new(2025, 12, 31) => 125, **(1..11).to_h { |month| [Date.new(2026, month, 28), 118] },
                 Date.new(2026, 12, 28) => 115, Date.new(2026, 12, 29) => 120, Date.new(2026, 12, 30) => 110, Date.new(2026, 12, 31) => 100 }
      index = create(:index, symbol: "^GSPC", current_price: 100, current_price_date: closes.keys.last)
      seed_asset_values(index, closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
      visit "/index-statistics"

      expect(rows("Where they stand")).to include("Run in progress, in days | 2 falls −16.7%", "Since the start of the year | −20.0% 2026")
    end
  end

  context "after a fall too small for one decimal" do
    before { driven_by(:rack_test) }

    it "gives it the decimals it needs" do
      days = (Date.new(2025, 12, 1)..Date.new(2026, 12, 2)).select(&:on_weekday?)
      last_closes = { days[-2] => 6978.6, days[-1] => 6978.3 }
      index = create(:index, symbol: "^GSPC", current_price: 6978.3, current_price_date: days.last)
      seed_asset_values(index, days) { |date, _i| { open: 6900, close: last_closes.fetch(date, 6900) } }
      visit "/index-statistics"

      expect(rows("Where they stand")).to include("From the record close | −0.004% Dec 1, 2026", "Run in progress, in days | 1 fall −0.004%")
    end
  end

  context "after a close without any change" do
    before { driven_by(:rack_test) }

    it "says so in place of a run" do
      days = [Date.new(2026, 11, 30), Date.new(2026, 12, 1), Date.new(2026, 12, 2)]
      index = create(:index, symbol: "^GSPC", current_price: 101, current_price_date: days.last)
      seed_asset_values(index, days) { |date, _i| { open: 100, close: date == days.first ? 100 : 101 } }
      visit "/index-statistics"

      expect(rows("Where they stand")).to include("Run in progress, in days | Unchanged")
    end
  end

  context "with the S&P 500 counted from different years" do
    before { driven_by(:rack_test) }

    it "gives the start of each history", :aggregate_failures do
      days = (Date.new(1955, 1, 3)..Date.new(1959, 1, 9)).select(&:on_weekday?)
      seed_asset_values(create(:index, symbol: "^GSPC", current_price: 100, current_price_date: days.last), days) do |_date, i|
        { open: 100, close: 100 + (i % 7) }
      end
      visit "/index-statistics"

      expect(rows("In their history")).to include("Worst and best | since 1957", "Longest runs | since 1957",
                                                  "Average by month | since 1955")
    end
  end

  context "before the first prices arrive" do
    before { driven_by(:rack_test) }

    it "explains itself", :aggregate_failures do
      visit "/index-statistics"

      expect(page).to have_css("h1", text: "The S&P 500 and the CAC 40 in figures").and have_no_css("table")
      expect(page).to have_text(I18n.t("movers.no_prices"))
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      %w[^FCHI ^GSPC].each { |symbol| seed(symbol) }
      emulate_width(320)
      visit "/fr/index-statistics"

      expect(page).to have_css(".period-table-container", count: 2)
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
