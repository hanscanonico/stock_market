# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Turn of the month" do
  include ActiveSupport::Testing::TimeHelpers

  def turn_sessions(sessions)
    sessions.group_by(&:beginning_of_month).values.flat_map { |month| [*month.first(3), month.last] }.drop(1)
  end

  # The block gives the change of a session in percent: is it one of a turn, and in what year.
  def seed_index(symbol, dates)
    sessions = dates.select(&:on_weekday?)
    turns = turn_sessions(sessions)
    close = 10_000.0
    seed_asset_values(create(:index, symbol: symbol), sessions) do |date, _i|
      close *= 1 + (yield(turns.include?(date), date.year) / 100.0)
      { close: close }
    end
  end

  # Both indexes gain 1% on each session of a turn. The others are flat in 2025, then lose 0.1% each.
  def seed_prices(symbol)
    seed_index(symbol, Date.new(2024, 12, 31)..Date.new(2026, 12, 21)) do |turn, year|
      next 1 if turn

      year == 2026 ? -0.1 : 0
    end
  end

  def table_rows(position) = all("table")[position].all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics with the answer, each decade and each year", :aggregate_failures do
      %w[^GSPC ^FCHI].each { |symbol| seed_prices(symbol) }
      visit "/market-statistics"
      within("main") { click_link "Turn of the month" }

      expect(page).to have_current_path("/turn-of-the-month")
      expect(page).to have_text("Since 2025, the average change of the S&P 500 was +1.00% on these sessions, against −0.05% on the others.")
      expect(page).to have_text("In the 2020s, it was +1.00% against −0.05%.")
      expect(page).to have_text("End to end, these 92 sessions add up to +150%, and the 407 others to −18%.")
      expect(page).to have_text("Up to the end of November 2026.")
      expect(page).to have_text("did better than another one in 2 of 2 years.")
      expect(table_rows(0)).to eq(["2020s +1.00% 100% −0.05% 0%", "All years +1.00% 100% −0.05% 0%"])
      expect(table_rows(2)).to eq(["2026 +54.9% −17.6%", "2025 +61.2% 0.0%"])
      expect(small_chart).to eq(
        label: "S&P 500: average change of a session around the turn of the month and of any other session, by decade",
        legend: ["turn of the month", "other sessions"], scale: %w[0.0% +0.5% +1.0%], names: ["2020s"],
        readings: ["2020s · turn of the month +1.00% · other sessions −0.05%"]
      )
    end

    # In 2019 a turn session loses twice as much as another one, yet the few of them lose less in all.
    it "counts a year per session, not in total, and speaks of the current decade", :aggregate_failures do
      seed_index("^GSPC", Date.new(2018, 12, 31)..Date.new(2021, 1, 4)) do |turn, year|
        falling, rising = turn ? [-0.2, 1] : [-0.1, 0]
        year == 2019 ? falling : rising
      end
      visit "/turn-of-the-month"

      expect(page).to have_text("In the 2020s, it was +1.00% against 0.00%.")
      expect(page).to have_text("end to end, up to the end of December 2020. On average, a session around the turn did better than another one in 1 of 2 years.")
      expect(page).to have_css("link[rel=canonical][href$='/turn-of-the-month']", visible: :all)
    end

    it "gives the dates of the next turn, then what the index has done since it began", :aggregate_failures do
      seed_prices("^GSPC")
      travel_to(Time.utc(2026, 12, 22, 12)) { visit "/turn-of-the-month" }
      expect(page).to have_text("The next turn of the month runs from Dec 31, 2026 to Jan 6, 2027.")

      seed_asset_values(Asset.find_by!(symbol: "^GSPC"), Date.new(2026, 12, 22)..Date.new(2026, 12, 31)) { |date, _i| { close: date.day == 31 ? 102 : 100 } }
      travel_to(Time.utc(2027, 1, 1, 12)) { visit "/turn-of-the-month" }
      expect(page).to have_text("Turn of the month, from Dec 31, 2026 to Jan 6, 2027: +2.0%, at the close of Dec 31, 2026.")
      expect(page).to have_no_text("The next turn of the month")
    end

    it "starts with the CAC 40 in French", :aggregate_failures do
      %w[^GSPC ^FCHI].each { |symbol| seed_prices(symbol) }
      visit "/fr/turn-of-the-month"

      expect(page).to have_title(/\AEffet de fin de mois\u00a0: le CAC 40 au changement de mois/)
      expect(page).to have_text("Depuis 2025, la variation moyenne du CAC 40 a été de +1,00 % lors de ces séances")
      expect(all("main h2").map(&:text)).to eq(["CAC 40 par décennie", "S&P 500 par décennie", "CAC 40 année par année", "S&P 500 année par année", "Bien lire ces tableaux", "Voir aussi"])
      expect(page.html).to include("Une explication avancée\u00a0:")
    end

    it "is linked from the page on weekdays, and explains itself before the first prices", :aggregate_failures do
      visit "/turn-of-the-month"
      expect(page).to have_text("No closing prices yet.")

      seed_prices("^GSPC")
      visit "/returns-by-weekday"
      within("main") { click_link "Turn of the month" }
      expect(page).to have_current_path("/turn-of-the-month")
      expect(page).to have_css("table", count: 2)
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits the four tables on the page", :aggregate_failures do
      %w[^GSPC ^FCHI].each { |symbol| seed_prices(symbol) }
      emulate_width(320)

      %w[/turn-of-the-month /fr/turn-of-the-month].each do |path|
        visit path
        expect(page).to have_css(".period-table-container", count: 4)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to eq([0, 0, 0, 0])
      end
    end
  end
end
