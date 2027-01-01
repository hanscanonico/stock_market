# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Triple witching days" do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2026, 12, 22, 9)) }

  # The index gains 2% on +rise+, loses 1% on +fall+, and doubles its volume on both.
  def seed_market(symbol, rise:, fall:, holidays: [], later: {})
    close = 1000.0
    sessions = (Date.new(2026, 5, 1)..Date.new(2026, 12, 21)).select(&:on_weekday?) - holidays
    seed_asset_values(create(:index, symbol: symbol), sessions) do |date, _i|
      close *= { rise => 1.02, fall => 0.99, **later }.fetch(date, 1)
      { close: close, volume: [rise, fall].include?(date) ? 200 : 100 }
    end
  end

  def seed_both
    seed_market("^GSPC", rise: Date.new(2026, 6, 18), fall: Date.new(2026, 9, 18), holidays: [Date.new(2026, 6, 19)])
    seed_market("^FCHI", rise: Date.new(2026, 12, 18), fall: Date.new(2026, 6, 19))
  end

  def table_rows(position) = all("table")[position].all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the list of statistics with the next dates and each past one", :aggregate_failures do
      seed_both
      visit "/market-statistics"
      within("main") { click_link "Triple witching days" }

      expect(page).to have_current_path("/triple-witching-days")
      expect(page).to have_title(/\ATriple Witching 2027: Dates/)
      expect(page).to have_text("Since 2026, the S&P 500 rose on 33% of these 3 days, against 1% of all sessions. Over the next five sessions, it rose 0% of the time, against 3%.")
      expect(page).to have_text("In the 2020s, those shares are 33% and 0%.")
      expect(page).to have_text("the volume was typically 2.0 times the usual level")
      expect(page).to have_css("li", text: "New York, 2027: Mar 19, Jun 17, Sep 17, and Dec 17", exact_text: true)
      expect(page).to have_css("li", text: "Paris, 2027: Mar 19, Jun 18, Sep 17, and Dec 17", exact_text: true)
      expect(table_rows(0)).to eq(["2020s 3 days +0.33% 33% 0.00% 0% 2.0×", "Any session +0.01% 1% +0.03% 3% —"])
      expect(table_rows(2)).to eq(["2026", "Dec 18 0.00% — 1.0×", "Sep 18 −1.00% 0.00% 2.0×", "Jun 18 +2.00% 0.00% 2.0×"])
      expect(table_rows(3)).to eq(["2026", "Dec 18 +2.00% — 2.0×", "Sep 18 0.00% 0.00% 1.0×", "Jun 19 −1.00% 0.00% 2.0×"])
    end

    it "draws what followed each expiry day, once five sessions have passed", :aggregate_failures do
      seed_market("^GSPC", rise: Date.new(2026, 6, 18), fall: Date.new(2026, 9, 18), later: { Date.new(2026, 9, 22) => 0.95 })
      visit "/triple-witching-days"

      chart = find("figure", text: "S&P 500 over the five sessions after each expiry day")
      expect(JSON.parse(chart["data-chart-reading-points-value"]).map { |_, _, (text)| text })
        .to eq(["Jun 18, 2026 · 0.00%", "Sep 18, 2026 · −5.00%"])
    end

    it "starts with Paris in French", :aggregate_failures do
      seed_both
      visit "/fr/triple-witching-days"

      expect(page).to have_title(/\AQuatre sorcières 2027\u00a0: dates et historique du CAC 40/)
      expect(page).to have_text("Depuis 2026, le CAC 40 a monté lors de 33 % de ces 3 journées")
      expect(all("main h2").map(&:text)).to eq(["Les prochaines dates", "CAC 40 les jours d'échéance, par décennie", "S&P 500 les jours d'échéance, par décennie",
                                                "CAC 40 à chaque échéance depuis 2015", "S&P 500 à chaque échéance depuis 2015", "Bien lire ces tableaux", "Voir aussi"])
      expect(page.html).to include("Paris, 2027\u00a0: 19 mars")
    end

    it "explains itself before the first prices, then shows one market alone", :aggregate_failures do
      visit "/triple-witching-days"
      expect(page).to have_text("No closing prices yet.")

      seed_market("^FCHI", rise: Date.new(2026, 12, 18), fall: Date.new(2026, 6, 19))
      visit "/triple-witching-days"
      expect(page).to have_text("Since 2026, the CAC 40 rose on 33% of these 3 days")
      expect(page).to have_css("table", count: 2)
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits the four tables on the page", :aggregate_failures do
      seed_both
      emulate_width(320)

      %w[/triple-witching-days /fr/triple-witching-days].each do |path|
        visit path
        expect(page).to have_css(".period-table-container", count: 4)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to eq([0, 0, 0, 0])
      end
    end
  end
end
