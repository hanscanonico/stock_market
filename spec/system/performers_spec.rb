# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Best and worst performing stocks" do
  include ActiveSupport::Testing::TimeHelpers

  let(:session) { Date.new(2026, 12, 21) }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 22, 9))
  end

  def stock_moving(symbol, name, from:, to:)
    dates = [session - 370, session - 365, Date.new(session.year - 1, 12, 31), session - 30, session].uniq.sort
    seed_asset_values(create(:stock, symbol: symbol, name: name), dates) { |date, _i| { close: date == session ? to : from } }
  end

  context "with no session yet in the new year" do
    let(:session) { Date.new(2026, 12, 31) }

    it "still names the year it ranks", :aggregate_failures do
      travel_to(Time.utc(2027, 1, 2, 9))
      stock_moving("NVDA", "Nvidia", from: 100.0, to: 120.0)
      visit "/best-performing-stocks"

      expect(page).to have_css("h1", text: "Best and worst performing US stocks of 2026")
      expect(page).to have_css("#year-to-date tr", text: /NVDA.*\+20\.0%/m)
    end
  end

  context "with a priced session" do
    before do
      stock_moving("NVDA", "Nvidia", from: 100.0, to: 822.4)
      stock_moving("NKE", "Nike", from: 100.0, to: 63.0)
    end

    it "opens from the movers page and ranks each period", :aggregate_failures do
      visit movers_path
      click_link "See the best and worst performers of the year"

      expect(page).to have_css("h1", text: "Best and worst performing US stocks of #{session.year}")
      expect(page).to have_css("section", count: 3)
      expect(page).to have_text("They are not a forecast.")
      within("#month") do
        expect(page).to have_text("2 stocks compared.")
        expect(page).to have_css("tr", text: /NVDA.*\+722\.4%/m).and have_css("tr", text: /NKE.*-37\.0%/m)
      end
    end

    it "opens from the footer and leads to the stock's page" do
      visit movers_path
      within("footer") { click_link "Best performers" }
      within("#year") { click_link "NVDA" }

      expect(page).to have_current_path(instrument_path("NVDA"))
    end

    it "reads in French", :aggregate_failures do
      visit "/fr/best-performing-stocks"

      expect(page).to have_css("h1", text: "Meilleures et pires performances des actions américaines en #{session.year}")
      within("#year") { expect(page).to have_text("2 actions comparées.") }
    end
  end

  it "leaves out a period that no stock covers", :aggregate_failures do
    seed_asset_values(create(:stock, symbol: "NEW"), [session - 31, session]) { |date, _i| { close: date == session ? 120.0 : 100.0 } }
    visit performers_path

    expect(page).to have_css("#month").and have_no_css("#year")
  end

  context "with a phone", :js do
    before do
      driven_by(:selenium_chrome_headless)
      accept_cookie_consent
      stock_moving("GOOGL", "Charles River Laboratories International Inc.", from: 100.0, to: 1234.56)
      stock_moving("CMCSA", "Biopharmaceuticals Telecommunications", from: 2000.0, to: 1234.56)
      emulate_width(360)
    end

    after { clear_emulated_width }

    it "shows every column of every table whole", :aggregate_failures do
      visit "/fr/best-performing-stocks"

      expect(page).to have_css("#year .positive", text: "+1\u202F134,6 %")
      expect(page.evaluate_script("[...document.querySelectorAll('.assets-table-container')].map(e => e.scrollWidth - e.clientWidth)")).to all(eq(0))
    end
  end

  it "explains itself before the first prices arrive" do
    visit performers_path

    expect(page).to have_text("No closing prices yet.")
  end
end
