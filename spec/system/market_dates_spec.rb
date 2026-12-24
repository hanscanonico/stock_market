# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Market dates" do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2026, 12, 23, 9)) }

  def table_rows = all("tbody tr").map { |row| row.text.squish }

  context "without JavaScript" do
    before { driven_by(:rack_test) }

    it "opens from the footer with the next dates, their hours and their pages", :aggregate_failures do
      visit root_path
      within("footer") { click_link "Market dates" }

      expect(page).to have_current_path("/market-dates")
      expect(page).to have_title(/\AFed, ECB and Triple Witching Dates 2027/)
      expect(page).to have_text("Next: Fed decision, Jan 27, 2027, at 2:00 PM in New York and 8:00 PM in Paris.")
      expect(table_rows.first(6)).to eq(["2027", "Jan 27 Fed decision 2:00 PM 8:00 PM", "Feb 4 ECB decision 8:15 AM 2:15 PM", "Mar 17 Fed decision 2:00 PM 7:00 PM",
                                         "Mar 18 ECB decision 9:15 AM 2:15 PM", "Mar 19 Triple witching All day All day"])
      expect(table_rows).to include("Jun 17 Triple witching, New York All day —", "Jun 18 Triple witching, Paris — All day")
      expect(all("tbody a").pluck(:href).uniq).to eq(%w[/fed-decision-days /ecb-decision-days /triple-witching-days])
    end

    it "offers the calendar to follow, to download and to paste", :aggregate_failures do
      visit "/market-dates"

      expect(find_link("Follow the calendar")[:href]).to match(%r{\Awebcal://[^/]+/market-dates\.ics\z})
      expect(page).to have_css(".code", text: %r{\Ahttp://[^/]+/market-dates\.ics\z})
      click_link "Download the file"
      expect(page.response_headers["Content-Type"]).to start_with("text/calendar")
    end

    it "speaks French, with the French file", :aggregate_failures do
      visit "/fr/market-dates"

      expect(page).to have_title(/\ACalendrier 2027\u00a0: réunions Fed, BCE et quatre sorcières/)
      expect(page).to have_text("Décision de la Fed, le 27 janvier 2027, à 20:00 à Paris et 14:00 à New York : c'est la prochaine date.")
      expect(all("thead th").map(&:text)).to eq(["Date", "Paris", "New York"])
      expect(table_rows.second).to eq("27 janv. Décision de la Fed 20:00 14:00")
      expect(find_link("Télécharger le fichier")[:href]).to eq("/fr/market-dates.ics")
      expect(first("tbody a")[:href]).to eq("/fr/fed-decision-days")
      expect(page).to have_css("link[rel=canonical][href$='/fr/market-dates']", visible: :all)
    end

    it "tells an expiry day without an hour, then no date at all", :aggregate_failures do
      travel_to(Time.utc(2027, 3, 19, 9))
      visit "/market-dates"
      expect(page).to have_text("Next: Triple witching, Mar 19, 2027.")

      allow(MarketCalendar).to receive(:since).and_return([])
      visit "/market-dates"
      expect(page).to have_no_text("Next:")
      expect(page).to have_no_css("table")
    end

    it "names the date after a decision once it is out", :aggregate_failures do
      { [18, 59] => "Next: Fed decision, Jan 27, 2027", [19, 0] => "Next: ECB decision, Feb 4, 2027" }.each do |time, text|
        travel_to(Time.utc(2027, 1, 27, *time))
        visit "/market-dates"
        expect(page).to have_text(text)
        expect(table_rows.second).to start_with("Jan 27 Fed decision")
      end
    end

    it "admits that the decisions of a year are missing", :aggregate_failures do
      visit "/market-dates"
      expect(page).to have_no_text("aren't here yet")

      stub_const("EcbMeetings::ALL", EcbMeetings::ALL.select { |meeting| meeting.date.year <= 2026 })
      visit "/market-dates"
      expect(page).to have_text("Some dates of the Fed or the ECB for 2027 aren't here yet.")
    end

    it "is offered beside the dates of each bank and of the expiries", :aggregate_failures do
      %w[^GSPC ^FCHI].each { |symbol| seed_asset_values(create(:index, symbol: symbol), (Date.new(2026, 11, 2)..Date.new(2026, 12, 22)).select(&:on_weekday?)) { { close: 100.0, volume: 10 } } }

      %w[/fed-decision-days /ecb-decision-days /triple-witching-days].each do |path|
        visit path
        click_link "Add these dates to your calendar"
        expect(page).to have_current_path("/market-dates")
      end
    end
  end

  context "on a screen 320 px wide", :js do
    after { clear_emulated_width }

    it "fits the table and the address on the page", :aggregate_failures do
      emulate_width(320)

      %w[/market-dates /fr/market-dates].each do |path|
        visit path
        expect(page).to have_css(".period-table-container")
        expect(page.evaluate_script("document.documentElement.scrollWidth")).to be <= 320
        expect(page.evaluate_script("(e => e.scrollWidth - e.clientWidth)(document.querySelector('.period-table-container'))")).to eq(0)
      end
    end
  end
end
