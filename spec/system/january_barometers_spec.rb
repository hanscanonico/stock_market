# frozen_string_literal: true

require "rails_helper"

RSpec.describe "January barometer" do
  # January 2020 rises and the rest of the year falls; January 2021 falls and the rest of the year rises.
  let(:moves) do
    { Date.new(2020, 1, 8) => 110.0, Date.new(2020, 1, 9) => 120.0, Date.new(2020, 3, 2) => 108.0,
      Date.new(2021, 1, 20) => 97.2, Date.new(2021, 3, 1) => 116.64 }
  end

  before do
    stub_const("JanuaryBarometers::IndexPage::SP500_SINCE", 2020)
    stub_const("JanuaryBarometers::IndexPage::CAC40_SINCE", 2020)
  end

  def seed_indexes(until_date, without: [])
    close = 100.0
    days = (Date.new(2019, 12, 2)..until_date).reject { |date| date.saturday? || date.sunday? || date.yday == 1 }
    bars = days.index_with { |date| close = moves.fetch(date, close) }.except(*without)
    %w[^GSPC ^FCHI].each do |symbol|
      seed_asset_values(create(:index, symbol: symbol), bars.keys) { |date, _i| { open: bars[date], close: bars[date] } }
    end
  end

  def names = all("h2 a").map(&:text)
  def rows = all("tbody tr").map { |row| row.all("th, td").map { |cell| cell.text.squish }.join(" | ") }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics and shows what followed each start of the year, then every year", :aggregate_failures do
      seed_indexes(Date.new(2022, 1, 5))
      visit "/market-statistics"
      within("main") { click_link "January barometer" }

      expect(names).to eq(["S&P 500", "CAC 40"])
      expect(page).to have_text("First five sessions of 2022, from Jan 3, 2022 to Jan 7, 2022: 0.0%, at the close of Jan 5, 2022.")
      expect(page).to have_text("After a January that rose, the S&P 500 rose from February to December in 0% of years. " \
                                "After a January that fell, in 100%. Over all years: 50%.")
      expect(rows.first(6)).to eq(["First 5 sessions up | 1 | 0% | −1.8%", "First 5 sessions down | 0 | — | —",
                                   "Any year, from session 5 | 2 | 50% | +3.1%", "January up | 1 | 0% | −10.0%",
                                   "January down | 1 | 100% | +20.0%", "Any year, from February | 2 | 50% | +5.0%"])
      expect(rows.grep(/\A\d{4}/).first(3)).to eq(["2022 | — | — | — | —", "2021 | 0.0% | −10.0% | +20.0% | +8.0%",
                                                   "2020 | +10.0% | +20.0% | −10.0% | +8.0%"])
    end

    context "with the best January in the last year" do
      let(:moves) { super().merge(Date.new(2022, 1, 20) => 145.8, Date.new(2022, 3, 1) => 131.22) }

      it "draws what followed each January, from the best to the worst", :aggregate_failures do
        seed_indexes(Date.new(2023, 1, 5))
        visit "/january-barometer"

        chart = first("figure", text: "What the rest of the year did, from the best January to the worst")
        expect(JSON.parse(chart["data-chart-reading-points-value"]).map(&:last))
          .to eq(["2022 · February to December −10.0% · January +25.0%", "2020 · February to December −10.0% · January +20.0%",
                  "2021 · February to December +20.0% · January −10.0%"])
        expect(chart.find(".small-chart-names", visible: :all).text(:all).squish).to eq("Best January Worst January")
      end
    end

    it "draws nothing before two years are complete" do
      seed_indexes(Date.new(2021, 2, 1))
      visit "/january-barometer"

      expect(page).to have_css("h2", text: "S&P 500").and have_no_css("figure")
    end

    it "puts the CAC 40 first in French, with January only", :aggregate_failures do
      seed_indexes(Date.new(2022, 1, 14))
      visit "/fr/january-barometer"

      expect(names).to eq(["CAC 40", "S&P 500"])
      expect(page).to have_text("Janvier 2022 : 0,0 %, à la clôture du 14 janvier 2022.", count: 2, normalize_ws: true)
      expect(page).to have_text("2022 : 0,0 % sur les cinq premières séances. Clôtures jusqu'au 14 janvier 2022.")
      expect(rows).to include("2021 | −10,0 % | +20,0 % | +8,0 %")
    end

    it "gives both signs once January is over" do
      seed_indexes(Date.new(2021, 2, 1))
      visit "/january-barometer"

      expect(page).to have_text("2021: 0.0% over the first five sessions, −10.0% in January. Closes up to Feb 1, 2021.")
    end

    it "does not announce a sign whose prices are missing" do
      seed_indexes(Date.new(2021, 2, 1), without: [Date.new(2021, 1, 4), Date.new(2021, 1, 5)])
      visit "/january-barometer"

      expect(page).to have_text("2021: −10.0% in January. Closes up to Feb 1, 2021.")
    end

    it "explains itself before the first prices arrive" do
      visit "/january-barometer"

      expect(page).to have_text("No closing prices yet.")
    end
  end

  context "on a screen 320 px wide", :js do
    # Selenium reuses one browser across examples, so the viewport must not leak.
    after { clear_emulated_width }

    it "fits the page and its tables", :aggregate_failures do
      seed_indexes(Date.new(2022, 1, 5))
      emulate_width(320)
      visit "/fr/january-barometer"

      expect(page).to have_css(".period-table-container", count: 4)
      expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
      expect(page.evaluate_script("(e => e.scrollWidth > e.clientWidth)(document.querySelector('.period-table-container'))")).to be(false)
    end
  end
end
