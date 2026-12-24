# frozen_string_literal: true

require "rails_helper"

RSpec.describe "CAC 40 on ECB decision days" do
  include ActiveSupport::Testing::TimeHelpers

  # Flat but for the hike of December 17 (+1%), and a rise of 3% three sessions later.
  def seed_prices(until_date = Date.new(2026, 12, 28))
    days = (Date.new(2026, 10, 1)..until_date).reject(&:on_weekend?)
    seed_asset_values(create(:index, symbol: "^FCHI", currency: "EUR"), days) do |date, _i|
      { close: 8000.0 * (date >= Date.new(2026, 12, 17) ? 1.01 : 1) * (date >= Date.new(2026, 12, 22) ? 1.03 : 1) }
    end
  end

  def table_rows(position) = all("table")[position].all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before do
      driven_by(:rack_test)
      travel_to(Time.utc(2026, 12, 29, 9))
      seed_prices
    end

    it "opens from the list of statistics and gives the deposit rate with each move", :aggregate_failures do
      visit "/market-statistics"
      within("main") { click_link "ECB decision days" }

      expect(page).to have_current_path("/ecb-decision-days")
      expect(page).to have_css("h1", text: "How the CAC 40 moved on each ECB decision", exact_text: true)
      expect(page).to have_text("The CAC 40 rose on 50% of the 2 decision days since 2026, against 3% of all sessions.")
      expect(page).to have_text("The next decision is due on Feb 4, 2027.")
      expect(table_rows(0).first(2)).to eq(["Rate raised 1 session +1.00% 100% up +3.00% 100% up", "Rate unchanged 1 session 0.00% 0% up 0.00% 0% up"])
      expect(table_rows(1)).to eq(["2026", "Dec 17 Raised to 2.75% +1.00% +3.00%", "Oct 29 Kept at 2.50% 0.00% 0.00%"])
      expect(page).to have_no_text("10-year")
      expect(page).to have_css("th[scope='rowgroup'][colspan='3']", text: "2026")
      expect(page).to have_text("These are the dates on the ECB's calendar.")
      expect(page).to have_text("or pay when it is below zero")
      expect(page).to have_text("The decisions and their dates come from the ECB.")

      within("main") { click_link "Fed decision days" }
      expect(page).to have_current_path("/fed-decision-days")
    end

    it "reads in French", :aggregate_failures do
      visit "/fr/ecb-decision-days"

      expect(page).to have_title(/\ACAC 40 et décisions de la BCE\u00a0: chaque réunion depuis 2015/)
      expect(page).to have_text("Le CAC 40 a monté lors de 50 % des 2 jours de décision depuis 2026, contre 3 % de toutes les séances.")
      expect(table_rows(1)[1]).to eq("17 déc. Relevé à 2,75 % +1,00 % +3,00 %")
      expect(page.html).to include("autre\u00a0: elle compte")
    end

    it "is linked from the guide on interest rates", :aggregate_failures do
      french_guide = Article.find("interest-rates-and-the-stock-market").slug(:fr)
      { "/articles/interest-rates-and-the-stock-market" => "the CAC 40 and each ECB decision",
        "/fr/articles/#{french_guide}" => "le CAC 40 et chaque décision de la BCE" }.each do |path, text|
        visit path
        click_link text

        expect(page).to have_current_path(%r{/ecb-decision-days\z})
      end
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits both tables on the page", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 29, 9))
      seed_prices
      emulate_width(320)

      %w[/ecb-decision-days /fr/ecb-decision-days].each do |path|
        visit path
        expect(page).to have_css(".period-table-container", count: 2)
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("[...document.querySelectorAll('.period-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to eq([0, 0])
      end
    end
  end
end
