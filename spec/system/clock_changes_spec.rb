# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clock changes" do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2026, 12, 23, 9)) }

  # A flat index, but for the changes given in percent on some sessions.
  def seed_market(symbol, moves, from: Date.new(2025, 1, 2), to: Date.new(2026, 12, 22), holidays: [])
    close = 10_000.0
    sessions = (from..to).select(&:on_weekday?) - holidays
    seed_asset_values(create(:index, symbol: symbol), sessions) do |date, _i|
      close *= 1 + (moves.fetch(date, 0) / 100.0)
      { close: close }
    end
  end

  def seed_new_york
    seed_market("^GSPC", { Date.new(2025, 3, 10) => -3, Date.new(2025, 11, 3) => 1, Date.new(2026, 3, 9) => 1, Date.new(2026, 11, 2) => -2 })
  end

  # Easter Monday 2026 comes a week after the change: here the exchange is closed on the Monday that follows it.
  def seed_paris
    seed_market("^FCHI", { Date.new(2025, 3, 31) => 2, Date.new(2026, 3, 31) => 4 }, holidays: [Date.new(2026, 3, 30)])
  end

  def table_rows(position) = all("table")[position].all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics with the answer, the hours, the averages and each year", :aggregate_failures do
      seed_new_york
      seed_paris
      visit "/market-statistics"
      within("main") { click_link "Clock changes" }

      expect(page).to have_current_path("/clock-changes")
      expect(page).to have_title(/\ADaylight Saving Time and Stocks: Results Since 1990/)
      expect(page).to have_text("Since 2025, the average change of the S&P 500 on the first session after the clocks go forward was −1.00%, and −0.50% after they go back, against −0.01% on any session.")
      expect(page).to have_text("Without the worst session of each kind (March 2025: −3.00%, November 2026: −2.00%), the averages are +1.00% and +1.00%.")
      expect(table_rows(0)).to eq(["Mar 14 to Mar 27 2027 4:00 AM to 12:30 PM 2:30 PM to 9:00 PM", "Oct 31 to Nov 6 2027 4:00 AM to 12:30 PM 2:30 PM to 9:00 PM", "Rest of the year 3:00 AM to 11:30 AM 3:30 PM to 10:00 PM"])
      expect(table_rows(1)).to eq(["Spring, clocks go forward 2 sessions −1.00% 50% +1.00% Mar 9, 2025", "Fall, clocks go back 2 sessions −0.50% 50% +1.00% Nov 1, 2026", "Any session −0.01% 0% —"])
      expect(table_rows(3)).to eq(["2026 +1.00% Mar 8 −2.00% Nov 1", "2025 −3.00% Mar 9 +1.00% Nov 2"])
      expect(table_rows(4)).to eq(["2026 +4.00% Mar 29 0.00% Oct 25", "2025 +2.00% Mar 30 0.00% Oct 26"])

      chart = first("figure", text: "Change on the first session after each clock change")
      expect(JSON.parse(chart["data-chart-reading-points-value"]).map { |_, _, (text)| text })
        .to eq(["Mar 9, 2025 · −3.00%", "Nov 2, 2025 · +1.00%", "Mar 8, 2026 · +1.00%", "Nov 1, 2026 · −2.00%"])
      expect(chart.find(".small-chart-names", visible: :all).all("span", visible: :all).map(&:text)).to eq(["2025"])
    end

    it "starts with Paris in French, and with the hours of New York", :aggregate_failures do
      seed_new_york
      seed_paris
      visit "/fr/clock-changes"

      expect(page).to have_title(/\AChangement d'heure 2027 et Bourse\u00a0: horaires et CAC 40/)
      expect(page).to have_text("Depuis 2025, la variation moyenne du CAC 40 lors de la première séance a été de +3,00 % après le passage à l'heure d'été et de 0,00 % après le passage à l'heure d'hiver, contre")
      expect(page).to have_css("link[rel=canonical][href$='/fr/clock-changes']", visible: :all)
      expect(table_rows(0).first).to eq("Du 14 mars au 27 mars 2027 14:30 à 21:00 04:00 à 12:30")
      expect(all("h2").map(&:text).second).to eq("CAC 40 après un changement d'heure")
    end

    it "keeps the hours before the first prices, and drops a gap that has ended", :aggregate_failures do
      travel_to(Time.utc(2027, 3, 27, 9))
      visit "/clock-changes"
      expect(page).to have_text("No closing prices yet.")
      expect(table_rows(0).first).to start_with("Mar 14 to Mar 27 2027")

      travel_to(Time.utc(2027, 3, 28, 9))
      visit "/clock-changes"
      expect(table_rows(0).first(2).map { |row| row[/\A.*? 20\d\d/] }).to eq(["Oct 31 to Nov 6 2027", "Mar 12 to Mar 25 2028"])
    end

    it "starts with the changes of 1990" do
      seed_market("^GSPC", {}, from: Date.new(1989, 3, 1), to: Date.new(1990, 4, 30))
      visit "/clock-changes"

      expect(table_rows(2)).to eq(["1990 0.00% Apr 1 —"])
    end

    it "gives the average alone after a single change", :aggregate_failures do
      seed_market("^FCHI", {}, from: Date.new(2026, 10, 1))
      visit "/clock-changes"

      expect(page).to have_text("Since 2026, the average change of the CAC 40 on the first session after the clocks go back was 0.00%").and have_no_text("Without the worst session")
      expect(table_rows(1).first).to eq("Fall, clocks go back 1 session 0.00% 0% —")
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits the five tables on the page", :aggregate_failures do
      seed_new_york
      seed_paris
      emulate_width(320)

      %w[/clock-changes /fr/clock-changes].each do |path|
        visit path
        expect(page).to have_css(".period-table-container", count: 5)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to eq([0, 0, 0, 0, 0])
      end
    end
  end
end
