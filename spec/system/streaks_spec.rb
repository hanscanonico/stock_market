# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Winning and losing streaks" do
  def seed(symbol, closes)
    closes = closes.transform_keys { |date| Date.iso8601(date) }
    seed_asset_values(create(:index, symbol: symbol), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  def runs = all("[id^=study_now_] strong, li strong").map { |run| run.find(:xpath, "..").text.squish }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      seed("^FCHI", "2026-08-31" => 100, "2026-09-30" => 110, "2026-10-30" => 100, "2026-11-27" => 90, "2026-11-30" => 95,
                    "2026-12-01" => 96, "2026-12-02" => 97, "2026-12-03" => 90, "2026-12-04" => 91, "2026-12-07" => 92)
      seed("^GSPC", "1957-03-01" => 10, "1957-03-04" => 100, "1957-03-05" => 95, "1957-03-06" => 90)
    end

    it "opens from the list of statistics on the CAC 40 in French, with the runs in progress first", :aggregate_failures do
      visit "/fr/market-statistics"
      within("main") { click_link "Séries de hausses et de baisses" }

      expect(page).to have_current_path("/fr/winning-and-losing-streaks")
      expect(first("h2").text).to eq("CAC 40")
      expect(runs.first(3)).to eq(
        ["À la clôture du 7 décembre 2026 : 2 séances de hausse d'affilée, jusqu'au 7 décembre 2026 (+2,2 %). " \
         "La dernière série au moins aussi longue : 3 séances, terminée le 2 décembre 2026.",
         "1 semaine de hausse, close le 4 décembre 2026 (+1,1 %).",
         "2 mois de baisse d'affilée, jusqu'en novembre 2026 (−13,6 %). La plus longue depuis 2026."]
      )
      expect(rows("CAC 40\u00a0: plus longues séries de mois")).to eq(["1 | 1 +10,0 % septembre 2026 | 2 −13,6 % novembre 2026"])
    end

    it "opens on the S&P 500 in English, from the day it held 500 stocks", :aggregate_failures do
      visit "/best-and-worst-days"
      click_link "Winning and losing streaks", match: :first

      expect(first("h2").text).to eq("S&P 500")
      expect(runs.first).to eq("At the close of Mar 6, 1957: 2 falling days in a row, up to Mar 6, 1957 (−10.0%). The longest since 1957.")
      expect(rows("S&P 500: longest runs of days")).to eq(["1 | — | 2 −10.0% Mar 6, 1957"])
    end
  end

  context "with runs in two years" do
    before { driven_by(:rack_test) }

    it "draws the longest of each year", :aggregate_failures do
      seed("^GSPC", "2025-12-30" => 100, "2025-12-31" => 90, "2026-01-02" => 99, "2026-01-05" => 103, "2026-01-06" => 101)
      visit "/winning-and-losing-streaks"

      chart = find("figure", text: "Longest runs of days in each year")
      columns = %w[above below].map { |side| chart.find("path.column-chart-#{side}", visible: :all)[:d].count("z") }
      expect(columns).to eq([1, 2])
      expect(chart).to have_text("2026").and have_text("2 rises in a row").and have_text("1 fall")
    end
  end

  context "with a run too small for one decimal" do
    before { driven_by(:rack_test) }

    it "gives it the decimals it needs, in both languages", :aggregate_failures do
      seed("^GSPC", "2026-12-01" => 6978.6, "2026-12-02" => 6978.3)

      { "/winning-and-losing-streaks" => "At the close of Dec 2, 2026: 1 falling day, on Dec 2, 2026 (−0.004%).",
        "/fr/winning-and-losing-streaks" => "À la clôture du 2 décembre 2026 : 1 séance de baisse, le 2 décembre 2026 (−0,004 %)." }.each do |path, run|
        visit path
        expect(runs.first).to start_with(run)
      end
    end
  end

  context "before the first prices arrive" do
    before { driven_by(:rack_test) }

    it "explains itself" do
      visit "/winning-and-losing-streaks"

      expect(page).to have_css("h1", text: "The longest winning and losing streaks").and have_no_css("table")
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      seed("^FCHI", "2008-08-29" => 100, "2008-09-30" => 80, "2008-10-10" => 78, "2008-10-13" => 87, "2008-10-20" => 70, "2008-11-03" => 60)
      emulate_width(320)
      visit "/fr/winning-and-losing-streaks"

      expect(page).to have_css(".period-table-container", count: 3)
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
