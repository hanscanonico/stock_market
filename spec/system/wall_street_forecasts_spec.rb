# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Wall Street's S&P 500 forecasts" do
  include ActiveSupport::Testing::TimeHelpers

  # 10% a year to 2014, then the S&P 500's own last closes.
  let(:closes) do
    steady = (1948..2014).to_h { |year| ["#{year}-12-31", 2_058.90 / (1.1**(2014 - year))] }
    steady.merge("2015-12-31" => 2_043.94, "2016-12-30" => 2_238.83, "2017-12-29" => 2_673.61, "2018-12-31" => 2_506.85,
                 "2019-12-31" => 3_230.78, "2020-12-31" => 3_756.07, "2021-12-31" => 4_766.18, "2022-12-30" => 3_839.50,
                 "2023-12-29" => 4_769.83, "2024-12-31" => 5_881.63, "2025-12-31" => 6_845.50, "2026-12-30" => 7_331.53)
  end

  def seed(closes)
    index = create(:index, symbol: "^GSPC", name: "S&P 500")
    seed_asset_values(index, closes.keys.map { |day| Date.parse(day) }) { |_date, i| { close: closes.values[i] } }
    index.refresh_price_cache!
  end

  def rows(table) = all("table")[table].all("tbody tr, tfoot tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      travel_to(Time.utc(2026, 12, 31, 12))
    end

    it "opens from the list of statistics and sets each forecast beside the year", :aggregate_failures do
      seed(closes)
      visit "/market-statistics"
      within("main") { click_link "Wall Street's S&P 500 forecasts" }

      expect(page).to have_text("Over the 9 full years below, the banks' figure missed the S&P 500's change by 13.6 percentage points " \
                                "on average: about as far off as simply expecting a usual year, which missed it by 12.8.")
      expect(page).to have_text("Their figure called for a rise in 9 of the 9 years. The S&P 500 rose in 8.")
      expect(rows(1)).to eq(["2026 | +10.4% 7,555 | +7.1% to Dec 30, 2026 | +10.4%", "2025 | +12.5% 6,614 closer guess | +16.4% | +10.3%",
                             "2024 | +1.7% 4,850 | +23.3% | +10.1% closer guess", "2023 | +6.2% 4,078 | +24.2% | +9.9% closer guess",
                             "2022 | +3.9% 4,950 closer guess | −19.4% | +10.3%", "2021 | +7.4% 4,035 | +26.9% | +10.1% closer guess",
                             "2020 | +2.7% 3,318 | +16.3% | +10.0% closer guess", "2019 | +21.9% 3,056 closer guess | +28.9% | +9.7%",
                             "2017 | +5.2% 2,356 | +19.4% | +9.8% closer guess", "2016 | +8.4% 2,216 | +9.5% | +9.8% closer guess"])
      within(all("table")[1]) { expect(page).to have_css(".article-down", text: "−19.4%", count: 1) }
      expect(page).to have_text("A usual year is the average yearly change of the S&P 500 from 1950 to the year before.")
    end

    it "draws each full year from the oldest, with what the banks said marked across it", :aggregate_failures do
      seed(closes)
      visit "/wall-street-forecasts"

      expect(small_chart[:names].compact_blank).to eq(%w[2017 2019 2021 2023 2025])
      expect(small_chart[:legend]).to eq(["The S&P 500 did", "The banks said"])
      expect(small_chart[:readings].map { [*it].join(" · ") }.values_at(0, 2, -1)).to eq(
        ["2016 · The S&P 500 did +9.5% · The banks said +8.4%", "2019 · The S&P 500 did +28.9% · The banks said +21.9%",
         "2025 · The S&P 500 did +16.4% · The banks said +12.5%"]
      )
    end

    it "follows next year's targets from the newest close until the year's last one is in", :aggregate_failures do
      seed(closes)
      visit "/wall-street-forecasts"

      expect(page).to have_text("The year-end targets that 12 banks gave in their outlooks for 2027. Source: Reuters via Investing.com, Dec 4, 2026.")
      expect(page).to have_text("Their average, 8,533, is +16.4% from the close of Dec 30, 2026, the newest of 2026.")
      expect(find("[id^=study_now_]").text.squish).to start_with("The S&P 500 is at +7.1% for 2026, at the close of Dec 30, 2026. " \
                                                                 "The S&P 500 is below all 12 targets, at the close of Dec 30, 2026.")
      expect(rows(0).values_at(0, 1, -2, -1)).to eq(["BofA Global Research | 7,800 | +6.4% | +6.4%",
                                                     "J.P. Morgan lowered to 7,700, per Reuters via BNN Bloomberg, Dec 15, 2026 | 8,200 | +11.8% | +11.8%",
                                                     "Average of the 12 | 8,533 | +16.4% | +16.4%",
                                                     "A usual year a yardstick, not a forecast | 8,092 | +10.4% | +10.4%"])
      expect(page).to have_link("lowered to 7,700, per Reuters via BNN Bloomberg, Dec 15, 2026", href: %r{\Ahttps://www\.bnnbloomberg\.ca/})
    end

    it "counts the year that ended from New Year's Day, and the targets passed since", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 1, 12))
      seed(closes.merge("2026-12-31" => 7_850))
      visit "/wall-street-forecasts"

      expect(page).to have_text("Over the 10 full years below").and have_text("Their figure called for a rise in 10 of the 10 years.")
      expect(page).to have_text("Their average, 8,533, is +8.7% from the last close of 2026.")
      expect(page).to have_text("The S&P 500 is at or above 1 of the 12 targets, at the close of Dec 31, 2026.")
      expect(rows(0).first).to eq("BofA Global Research | 7,800 | −0.6% | −0.6% passed")
      expect(rows(1).first).to eq("2026 | +10.4% 7,555 | +14.7% | +10.4%")
    end

    it "links every figure to its article", :aggregate_failures do
      seed(closes)
      visit "/wall-street-forecasts"

      links = all("h2#sources ~ ul li a")
      expect(links.size).to eq(WallStreetTargets.forecasts.size)
      expect(links.pluck(:href)).to all(start_with("https://"))
      expect(page).to have_text("except for 2027: there, it is the average of the targets in a list of banks.")
      expect(page).to have_text("2024: 4,850, the average of the investment banks' targets compiled by Fortune, on Dec 22, 2023. Fortune, Dec 23, 2023")
    end

    it "says it in French", :aggregate_failures do
      seed(closes)
      visit "/fr/wall-street-forecasts"

      expect(page).to have_text("Sur les 9 années complètes ci-dessous, le chiffre des banques s'est écarté de la variation du S&P 500 " \
                                "de 13,6 points de pourcentage en moyenne : à peu près autant que le simple pari d'une année ordinaire", normalize_ws: true)
      expect(page).to have_text("Le S&P 500 est sous les 12 objectifs, à la clôture du 30 décembre 2026.", normalize_ws: true)
      expect(rows(1).second.tr("\u00A0\u202F", "  ")).to eq("2025 | +12,5 % 6 614 plus juste | +16,4 % | +10,3 %")
    end

    it "keeps the targets without the columns of a price, before one is known", :aggregate_failures do
      seed(closes)
      Asset.find_by!(symbol: "^GSPC").update_columns(current_price: nil)
      visit "/wall-street-forecasts"

      expect(page).to have_no_css("[id^=study_now_]").and have_text("Their average, 8,533")
      expect(first("table").all("thead th").map(&:text)).to eq(["Bank", "Target", "For the year"])
      expect(rows(0).last).to eq("A usual year a yardstick, not a forecast | 8,092 | +10.4%")
    end

    it "explains itself before the first prices arrive" do
      visit "/wall-street-forecasts"

      expect(page).to have_text("No closing prices yet.").and have_no_css("table")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows the whole tables, in both languages", :aggregate_failures do
      seed(closes)
      emulate_width(320)

      ["/wall-street-forecasts", "/fr/wall-street-forecasts"].each do |path|
        visit path

        expect(page).to have_css(".period-table-container", count: 2)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0)), path
      end
    end
  end
end
