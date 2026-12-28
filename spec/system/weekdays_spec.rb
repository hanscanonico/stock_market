# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Returns by weekday" do
  def seed(symbol, from, closes)
    dates = (Date.iso8601(from)..).lazy.select(&:on_weekday?).first(closes.size)
    seed_asset_values(create(:index, symbol: symbol), dates) { |_date, index| { open: closes[index], close: closes[index] } }
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr, tfoot tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      seed("^FCHI", "2026-12-04", [100, 98, 98, 99.96, 99.96, 102.9588])
      seed("^GSPC", "1957-03-01", [10, 100, 101, 101, 101, 101, 95.95])
    end

    it "opens from the list of statistics on the CAC 40 in French", :aggregate_failures do
      visit "/fr/market-statistics"
      within("main") { click_link "Performance par jour de la semaine" }

      expect(page).to have_current_path("/fr/returns-by-weekday")
      expect(first("h2").text).to eq("CAC 40")
      expect(rows("CAC 40\u00a0: variation moyenne et part de hausses par jour de la semaine")).to eq(
        ["Lundi | −2,00 % 0 % | −2,00 % 0 % | −2,00 % 0 %",
         "Mardi | 0,00 % 0 % | 0,00 % 0 % | 0,00 % 0 %",
         "Mercredi | +2,00 % 100 % | +2,00 % 100 % | +2,00 % 100 %",
         "Jeudi | 0,00 % 0 % | 0,00 % 0 % | 0,00 % 0 %",
         "Vendredi | +3,00 % 100 % | +3,00 % 100 % | +3,00 % 100 %",
         "Ensemble | +0,60 % 40 % | +0,60 % 40 % | +0,60 % 40 %"]
      )
      expect(page).to have_text("Depuis 2026, son meilleur jour en moyenne est le vendredi (+3,00 %) et son moins bon le lundi (−2,00 %).")
      expect(page).to have_text("les moyennes du meilleur et du moins bon jour de la semaine sont séparées d'environ 5,00 %. D'une séance à l'autre, l'indice bouge de 1,40 %")
    end

    it "opens on the S&P 500 in English, from the day it held 500 stocks", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "Returns by weekday" }

      expect(first("h2").text).to eq("S&P 500")
      expect(page).to have_text("Since 1957, its best day on average is Tuesday (+1.00%) and its worst is Monday (−5.00%).")
      expect(page).to have_text("Sessions from Mar 4, 1957 to Mar 11, 1957.")
      expect(small_chart).to eq(
        label: "S&P 500: average change of each weekday, over the whole history and over the last 10 years",
        legend: ["since 1957", "last 10 years"], scale: %w[−4% −2% 0%], names: %w[Mon Tue Wed Thu Fri],
        readings: ["Monday · since 1957 −5.00% · last 10 years −5.00%", "Tuesday · since 1957 +1.00% · last 10 years +1.00%",
                   "Wednesday · since 1957 0.00% · last 10 years 0.00%", "Thursday · since 1957 0.00% · last 10 years 0.00%",
                   "Friday · since 1957 0.00% · last 10 years 0.00%"]
      )
    end
  end

  context "with a best day that changed in the last 10 years" do
    before { driven_by(:rack_test) }

    it "names the best and worst day of each period, and puts the gap of the whole history in scale", :aggregate_failures do
      fridays = (Date.new(2014, 1, 3)..Date.new(2025, 12, 26)).step(28).index_with(100)
      weeks = { Date.new(2014, 1, 6) => [110, 100, 100, 100], Date.new(2026, 1, 5) => [100, 105, 100, 100, 100] }
      closes = weeks.flat_map { |monday, week| week.each_with_index.map { |close, day| [monday + day, close] } }.to_h.merge(fridays)
      seed_asset_values(create(:index, symbol: "^GSPC"), closes.keys.sort) { |date, _i| { open: closes[date], close: closes[date] } }
      visit "/returns-by-weekday"

      expect(page).to have_text("Since 2014, its best day on average is Monday (+5.00%) and its worst is Wednesday (−2.38%). " \
                                "Over the last 10 years, the best is Tuesday (+5.00%) and the worst is Wednesday (−4.76%).")
      expect(page).to have_css("strong", text: "Since 2014, the averages of the best and the worst weekday are about 7.38% apart. " \
                                               "On any one day, the index moves by 0.17% on average, up or down.")
      expect(small_chart).to include(
        readings: ["Monday · since 2014 +5.00% · last 10 years 0.00%", "Tuesday · since 2014 −2.05% · last 10 years +5.00%",
                   "Wednesday · since 2014 −2.38% · last 10 years −4.76%", "Thursday · since 2014 0.00% · last 10 years 0.00%",
                   "Friday · since 2014 0.00% · last 10 years 0.00%"]
      )
    end
  end

  context "before the first prices arrive" do
    before { driven_by(:rack_test) }

    it "explains itself", :aggregate_failures do
      visit "/returns-by-weekday"

      expect(page).to have_css("h1", text: "Stock market returns by day of the week").and have_no_css("table")
      expect(page).to have_text(I18n.t("movers.no_prices"))
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      seed("^FCHI", "2026-12-04", [100, 98, 98, 99.96, 99.96, 102.9588])
      emulate_width(320)
      visit "/fr/returns-by-weekday"

      expect(page).to have_css(".period-table-container", count: 1)
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
