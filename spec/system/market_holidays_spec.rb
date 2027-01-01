# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock market holidays" do
  include ActiveSupport::Testing::TimeHelpers

  let(:shut) do
    %w[1989-11-23 1989-12-25 1990-01-01 1990-02-19 1990-04-13 1990-05-28 1990-07-04 1990-09-03 1990-11-22 1990-12-25
       1991-01-01]
  end

  before do
    driven_by(:rack_test) unless RSpec.current_example.metadata[:js]
    seed_holiday_market(Date.new(1989, 11, 1)..Date.new(1991, 1, 31), shut: shut,
                                                                      changes: { "1989-11-22" => 1.01, "1989-12-22" => 1.01,
                                                                                 "1990-07-03" => 1.01 })
  end

  def new_york(time) = ActiveSupport::TimeZone["America/New_York"].parse(time)
  def rows(id) = all("##{id} tr").map { |row| row.all("th, td").map { it.text.squish }.join(" | ") }

  it "opens from the list of statistics on the top line, the closing days and the sessions around the past ones",
     :aggregate_failures do
    travel_to(new_york("2027-01-15 17:00"))
    visit "/market-statistics"
    within("main") { click_link "Stock market holidays" }

    expect(page).to have_css("h1", text: "Stock Market Holidays 2027 and 2028")
    expect(find_by_id("market_status")).to have_text("New York is closed now, and on Monday, January 18, " \
                                                     "for Martin Luther King Jr. Day.")
    expect(find_by_id("martin-luther-king-2027")).to have_text("Martin Luther King Jr. Day Next Closed all day")
    expect(page).to have_css(".market-holidays-next", count: 1)
    expect(find_by_id("day-after-thanksgiving-2027")).to have_text("Closes at 1:00 PM")
    expect(find_by_id("independence-eve-2028")).to have_text("Day before Independence Day")
    expect(find_by_id("market_holidays_answer")).to have_text(
      "From 1989 to 1989, the S&P 500 rose on the session before a closing day 2 times out of 2 (100%), against 5% " \
      "of all sessions. Since 1990, 1 times out of 9 (11%), against 0%."
    )
    expect(rows("market_holidays_table")).to include("Independence Day | 1 since 1990, too few to count",
                                                     "All | 3 of 11 27% | 1 of 9 11% | 0 of 11 0%",
                                                     "Any session | 1% | 0% | 1%")
    expect(page).to have_link("Follow the calendar", href: "webcal://www.example.com/market-dates.ics")
  end

  it "counts each closing day with enough cases", :aggregate_failures do
    stub_const("MarketHolidays::IndexPage::FEWEST_CASES", 1)
    travel_to(new_york("2027-01-15 17:00"))
    visit "/stock-market-holidays"

    expect(rows("market_holidays_table")).to include("Independence Day | 1 of 1 | 1 of 1 | 0 of 1",
                                                     "Thanksgiving | 1 of 2 | 0 of 1 | 0 of 2")
    expect(page).to have_no_text("too few to count")
  end

  it "shows a French reader Paris first, as far as it has published", :aggregate_failures do
    travel_to(new_york("2027-03-15 10:00"))
    visit "/fr/stock-market-holidays"

    expect(all("main h3").map(&:text)).to eq(["Paris, 2027", "New York, 2027", "New York, 2028"])
    expect(find_by_id("market_status")).to have_text("La Bourse de Paris est ouverte aujourd'hui jusqu'à 17:30.")
    expect(find_by_id("paris-good-friday-2027")).to have_text("Vendredi saint Prochain Fermée toute la journée")
    expect(find_by_id("paris-new-years-eve-2027")).to have_text("Saint-Sylvestre Ferme à 14:05")
    expect(find_by_id("day-after-thanksgiving-2027")).to have_text("Ferme à 19:00")
    expect(page).to have_text("Les jours de fermeture de Paris en 2028 ne sont pas encore publiés.")
    expect(page).to have_no_css("#paris-christmas-eve-2028")
  end

  it "is linked from the market dates and from the closing day that Markets today names", :aggregate_failures do
    travel_to(new_york("2027-01-15 17:00"))
    visit "/market-dates"
    click_link "Stock market holidays"
    expect(page).to have_current_path("/stock-market-holidays")

    visit "/markets-today"
    click_link "Every closing day"
    expect(page).to have_current_path("/stock-market-holidays")
  end

  it "loads the top line again once it stops being true, and on a page shown again from the history", :js do
    allow(MarketHolidays::IndexPage).to receive(:build).and_wrap_original do |build, **options|
      soon = Time.zone.at(Process.clock_gettime(Process::CLOCK_REALTIME)) + 3.seconds
      build.call(**options).tap { |built| allow(built).to receive(:changes_at).and_return(soon) }
    end
    travel_to(new_york("2027-01-19 15:59"))
    visit "/stock-market-holidays"
    expect(find_by_id("market_status")).to have_text("New York is open today until 4:00 PM.")

    travel_to(new_york("2027-01-19 16:01"))
    expect(find_by_id("market_status")).to have_text("New York is closed now.", wait: 10)
    expect(page).to have_css("h1", text: "Stock Market Holidays 2027 and 2028")

    within(".see-also") { click_link "Market dates" }
    expect(page).to have_current_path("/market-dates")
    travel_to(new_york("2027-01-20 10:00"))
    sleep 3
    page.go_back
    expect(find_by_id("market_status")).to have_text("New York is open today until 4:00 PM.", wait: 10)
  end

  it "asks again a few times, later, while the answer still gives the time already past", :js do
    soon = Time.zone.at(Process.clock_gettime(Process::CLOCK_REALTIME)) + 3.seconds
    allow(MarketHolidays::IndexPage).to receive(:build).and_wrap_original do |build, **options|
      build.call(**options).tap { |built| allow(built).to receive(:changes_at).and_return(soon) }
    end
    travel_to(new_york("2027-01-19 11:00"))
    visit "/stock-market-holidays"
    page.execute_script(<<~JS)
      window.frameLoads = 0
      const frame = document.getElementById("market_status")
      frame.addEventListener("turbo:frame-load", () => window.frameLoads++)
      frame.dataset.reloadAtRetryAfterValue = "100"
      frame.dataset.reloadAtTriesValue = "3"
    JS

    expect(page).to have_css("#market_status[complete]", wait: 10)
    Timeout.timeout(10) { sleep 0.1 until page.evaluate_script("window.frameLoads") == 4 }
    sleep 1
    expect(page.evaluate_script("window.frameLoads")).to eq(4)
  end
end
