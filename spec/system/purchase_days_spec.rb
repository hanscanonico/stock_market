# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Which day of the month to invest" do
  # Closes at 100, but in 2020 for the ten 10ths that were weekdays, at 50, and the nine 20ths, at 250.
  def seed(symbol)
    dates = (Date.new(2015, 12, 31)..Date.new(2026, 1, 2)).select(&:on_weekday?)
    index = create(:index, symbol: symbol, current_price: 100, current_price_date: dates.last)
    seed_asset_values(index, dates) do |date, _i|
      close = { 10 => 50, 20 => 250 }.fetch(date.day, 100) if date.year == 2020
      { open: 100, close: close || 100 }
    end
  end

  def rows = all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the guide, with each date's result and its gap to the 1st", :aggregate_failures do
      seed("^SP500TR")
      visit "/articles/dollar-cost-averaging"
      click_link "what each day of the month gave"

      expect(page).to have_current_path("/monthly-investing-day")
      expect(page).to have_text("Dividends reinvested. Up to Dec 31, 2025.")
      expect(rows).to eq(["1st | $12,000 0.0%", "5th | $12,000 0.0%", "10th | $13,000 +8.3%", "15th | $12,000 0.0%",
                          "20th | $11,460 −4.5%", "25th | $12,000 0.0%", "Last session | $12,000 0.0%",
                          "Best date | $13,000 10th", "Worst date | $11,460 20th"])
    end

    it "puts the CAC 40 first in French, in euros and without dividends", :aggregate_failures do
      %w[^SP500TR ^FCHI].each { |symbol| seed(symbol) }
      visit "/fr/market-statistics"
      within("main") { click_link "Quel jour du mois investir" }

      expect(page).to have_current_path("/fr/monthly-investing-day")
      expect(all("h2 a").map(&:text)).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("Hors dividendes. Jusqu'au 31 décembre 2025.")
      expect(rows.first(3)).to eq(["1er | 12 000 € 0,0 %", "5 | 12 000 € 0,0 %", "10 | 13 000 € +8,3 %"])
      expect(rows).to include("Meilleure date | 13 000 € le 10", "Pire date | 11 460 € le 20")
    end

    it "explains itself before the first prices arrive", :aggregate_failures do
      visit "/monthly-investing-day"

      expect(page).to have_css("h1", text: "Which day of the month to invest?").and have_no_css("table")
      expect(page).to have_text(I18n.t("movers.no_prices"))
    end
  end

  context "with 20 years of prices" do
    before { driven_by(:rack_test) }

    it "answers in one sentence" do
      values = Assets::PurchaseDaysService::DAYS.index_with(50_000.0).merge(7 => 50_500.0)
      period = Assets::PurchaseDaysService::Period.new(years: 20, values: values)
      allow(Assets::PurchaseDaysService).to receive(:call).and_return(nil)
      allow(Assets::PurchaseDaysService).to receive(:call).with(symbol: "^SP500TR", years: [10, 20, 30]).and_return(
        Assets::PurchaseDaysService::Result.new(last_date: Date.new(2025, 12, 31), periods: [period])
      )
      visit "/monthly-investing-day"

      expect(page).to have_text("Over 20 years, $24,000 invested month by month became $50,500 on the best date " \
                                "and $50,000 on the worst: a gap of 1.0%.")
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "fits the page", :aggregate_failures do
      seed("^FCHI")
      emulate_width(320)
      visit "/fr/monthly-investing-day"

      expect(page).to have_css(".period-table-container", count: 1)
      expect(page.evaluate_script("document.documentElement.scrollWidth <= innerWidth")).to be(true)
    end
  end
end
