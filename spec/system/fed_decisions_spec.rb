# frozen_string_literal: true

require "rails_helper"

RSpec.describe "S&P 500 on Fed decision days" do
  include ActiveSupport::Testing::TimeHelpers

  # Flat but for the hikes of September 16 (-1%) and December 9 (+2%), and a fall of 4% two sessions after the second.
  def seed_prices(until_date, from: Date.new(2026, 9, 1))
    days = (from..until_date).reject(&:on_weekend?)
    seed_asset_values(create(:index, symbol: "^GSPC"), days) do |date, _i|
      { close: 100.0 * (date >= Date.new(2026, 9, 16) ? 0.99 : 1) * (date >= Date.new(2026, 12, 9) ? 1.02 : 1) *
        (date >= Date.new(2026, 12, 11) ? 0.96 : 1) }
    end
    seed_asset_values(create(:interest_rate, symbol: "^TNX"), days) do |date, _i|
      { close: date >= Date.new(2026, 12, 9) ? 4.93 : { Date.new(2026, 10, 28) => 5.004 }.fetch(date, 5.0) }
    end
  end

  def table_rows(position) = all("table")[position].all("tbody tr").map { |row| row.text.delete("\u2060").squish }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      travel_to(Time.utc(2026, 12, 23, 9))
    end

    it "opens from the footer and compares hikes and holds with any session", :aggregate_failures do
      seed_prices(Date.new(2026, 12, 22))
      visit root_path
      within("footer") { click_link "Fed decision days" }

      expect(page).to have_current_path("/fed-decision-days")
      expect(page).to have_text("The S&P 500 rose on 33% of the 3 decision days since 2026, against 1% of all sessions. " \
                                "Its average change was +0.33%, against −0.04%.")
      expect(page).to have_text("The next decision is due on Jan 27, 2027.")
      within("main") { expect(page).to have_link("ECB decision days", href: "/ecb-decision-days") }
      expect(table_rows(0)).to eq(["Rate raised 2 sessions +0.50% 50% up −2.00% 0% up", "Rate unchanged 1 session 0.00% 0% up 0.00% 0% up",
                                   "Any session 80 sessions −0.04% 1% up −0.20% 3% up"])
      expect(table_rows(1)).to eq(["2026", "Dec 9 Raised to 4.00–4.25% +2.00% −4.00% −0.07", "Oct 28 Kept at 3.75–4.00% 0.00% 0.00% 0.00",
                                   "Sep 16 Raised to 3.75–4.00% −1.00% 0.00% 0.00"])
      expect(all("ul li").map(&:text)).to include("Jan 27, 2027", "Nov 17, 2027")
      expect(page).to have_no_text("Oct 27, 2027")
    end

    it "draws the index on each decision day, oldest first", :aggregate_failures do
      seed_prices(Date.new(2026, 12, 22))
      visit "/fed-decision-days"

      chart = find("figure", text: "S&P 500 on each decision day")
      expect(JSON.parse(chart["data-chart-reading-points-value"]).map { |_, _, (text)| text.delete("\u2060") })
        .to eq(["Sep 16, 2026 · Raised to 3.75–4.00% · −1.00%", "Oct 28, 2026 · Kept at 3.75–4.00% · 0.00%",
                "Dec 9, 2026 · Raised to 4.00–4.25% · +2.00%"])
    end

    it "reads in French", :aggregate_failures do
      seed_prices(Date.new(2026, 12, 11))
      visit "/fr/fed-decision-days"

      expect(page).to have_title(/\AS&P 500 et décisions de la Fed\u00a0: chaque réunion depuis 2015/)
      expect(page).to have_text("La prochaine décision est attendue le 27 janvier 2027.")
      expect(table_rows(1).first(2)).to eq(["2026", "9 déc. Relevé à 4,00–4,25 % +2,00 % — −0,07"])
      expect(page.html).to include("autre\u00a0: elle compte")
    end

    it "shows the moves of a decision before its outcome is added, and leaves it out of the comparison", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 28, 9))
      stub_const("FedMeetings::ALL", [RateDecision.new(date: Date.new(2026, 12, 9), rate: 4.25, previous: 4.0),
                                      RateDecision.new(date: Date.new(2027, 1, 27), rate: nil, previous: 4.25)])
      seed_prices(Date.new(2027, 1, 27))
      visit "/fed-decision-days"

      expect(table_rows(1).first(3)).to eq(["2027", "Jan 27 Decision not added yet 0.00% — 0.00", "2026"])
      expect(table_rows(0).size).to eq(2)
      expect(page).to have_text("of the 2 decision days since 2026")
      expect(page).to have_no_text("The next decision")
    end

    it "explains itself before the first prices and before the first decision they cover", :aggregate_failures do
      visit "/fed-decision-days"
      expect(page).to have_text("No closing prices yet.")

      seed_prices(Date.new(2026, 12, 22), from: Date.new(2026, 12, 14))
      visit "/fed-decision-days"
      expect(page).to have_text("No closing prices yet.")
    end

    it "is linked from the guide on interest rates", :aggregate_failures do
      french_guide = Article.find("interest-rates-and-the-stock-market").slug(:fr)
      { "/articles/interest-rates-and-the-stock-market" => "how the S&P 500 moved on each Fed decision",
        "/fr/articles/#{french_guide}" => "ce qu'a fait le S&P 500 à chaque décision de la Fed" }.each do |path, text|
        visit path
        click_link text

        expect(page).to have_current_path(%r{/fed-decision-days\z})
      end
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits both tables on the page", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 9))
      seed_prices(Date.new(2026, 12, 22))
      emulate_width(320)

      %w[/fed-decision-days /fr/fed-decision-days].each do |path|
        visit path
        expect(page).to have_css(".period-table-container", count: 2)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to eq([0, 0])
      end
    end
  end
end
