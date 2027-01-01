# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Golden and death crosses" do
  # Flat, a step up, a crash, then a new high.
  let(:cycle) { ([100] * 210) + ([110] * 90) + ([50] * 160) + ([130] * 190) }

  def seed(symbol, closes = cycle)
    sessions = (Date.new(2022, 1, 3)..).lazy.select(&:on_weekday?).first(closes.size)
    seed_asset_values(create(:index, symbol: symbol), sessions) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  def rows(caption)
    within("[aria-label='#{caption}']") { all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") } }
  end

  def section(name) = find("h2", text: name)
  def state(name) = section(name).first("~ p").text
  def summary(name) = section(name).first("~ ul").all("li").map(&:text)

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics with the last cross, what followed and each pair", :aggregate_failures do
      seed("^GSPC")
      visit "/market-statistics"
      within("main") { click_link "Golden and death crosses" }

      expect(page).to have_current_path("/golden-death-crosses")
      expect(state("S&P 500")).to start_with("The last cross was a golden cross, on ")
      expect(summary("S&P 500")).to include("Golden crosses since 2022: 2. Death crosses: 1.",
                                            "In 1 of 1 cases, the index was higher at the next golden cross than at the death cross: " \
                                            "each time, selling on the first and buying back on the second meant paying more.")
      expect(rows("S&P 500: what followed the crosses").map { |row| row.split(" | ").first }).to eq(["Golden cross", "Death cross", "Any day"])
      expect(rows("S&P 500: every death cross and the golden cross that followed").size).to eq(2)
    end

    it "draws the change from each death cross to the next golden cross, oldest first", :aggregate_failures do
      seed("^GSPC", cycle + ([60] * 160) + ([50] * 190) + ([55] * 90))
      visit "/golden-death-crosses"

      changes = all("[aria-label^='S&P 500: every death cross'] tbody tr").map { |row| row.all("td").last.text }
      chart = find("figure", text: "Change from each death cross to the next golden cross")
      drawn = JSON.parse(chart["data-chart-reading-points-value"]).map { |_, _, (text)| text }
      expect(drawn.map { |text| text.split(" · ").last }).to eq(changes.grep_v("—").reverse)
      expect(drawn.size).to eq(2)
      expect(drawn.first).to match(/\A\w{3} \d+, \d{4} to \w{3} \d+, \d{4} · /)
    end

    it "speaks French, with the CAC 40 first", :aggregate_failures do
      %w[^GSPC ^FCHI].each { |symbol| seed(symbol) }
      visit "/fr/golden-death-crosses"

      expect(all("h2").first(2).map(&:text)).to eq(["CAC 40", "S&P 500"])
      expect(state("CAC 40")).to start_with("Le dernier croisement est un golden cross, le ")
    end

    it "says that the averages are close on the day of a cross, rather than 0.0% apart" do
      seed("^GSPC", ([100] * 210) + [102])
      visit "/golden-death-crosses"

      expect(section("S&P 500").first("~ [id^=study_now_]")).to have_text("The 50-day average is less than 0.1% above the 200-day average, at the close of")
    end

    it "explains itself before the first prices arrive" do
      visit "/golden-death-crosses"

      expect(page).to have_text("No closing prices yet.").and have_no_css("table")
    end
  end

  context "with the page open during a session", :js do
    include ActiveSupport::Testing::TimeHelpers

    include_context "with live quotes"

    before do
      accept_cookie_consent
      travel_to(Time.utc(2026, 12, 23, 17))
    end

    it "announces the cross that the current price makes" do
      closes = ([100] * 340) + ([101] * 10)
      sessions = 0.step.lazy.map { |back| Date.new(2026, 12, 22) - back }.select(&:on_weekday?).first(closes.size).reverse
      seed_asset_values(create(:index, symbol: "^GSPC"), sessions) { |_date, i| { open: closes[i], close: closes[i] } }
      visit "/golden-death-crosses"
      expect(page).to have_css("[id^=index_now_]", text: "101.00").and have_no_text("a death cross if the session ends there")

      publish(live_quote("^GSPC", price: 88.0, previous_close: 101.0))
      expect(page).to have_text("the 50-day average falls below the 200-day average: a death cross if the session ends there.")
    end
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }

    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "shows whole tables", :aggregate_failures do
      seed("^FCHI")
      emulate_width(320)
      visit "/fr/golden-death-crosses"

      expect(page).to have_css("tbody tr", text: "N'importe quel jour")
      wide = "[...document.querySelectorAll('html, .period-table-container')].filter((e) => e.scrollWidth > e.clientWidth).length"
      expect(page.evaluate_script(wide)).to eq(0)
    end
  end
end
