# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks after wars and attacks" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test) unless RSpec.current_example.metadata[:js]
    travel_to(Time.utc(2022, 5, 2, 22))
  end

  def seed
    dates = seed_war_market
    stub_war_list("september_11" => { news: dates[101] }, "ukraine" => { news: dates[300], after_close: true },
                  "iran_2026" => { news: dates[500] })
    dates
  end

  def rows(id) = all("##{id} tbody tr").map { |row| row.all("th, td").map { it.text.squish }.join(" | ") }

  it "opens from the list of statistics on the answer, each case and the rule", :aggregate_failures do
    seed
    visit "/market-statistics"
    within("main") { click_link "Stocks after wars and attacks" }

    expect(page).to have_text("A month after a war or an attack, the S&P 500 was higher in 2 cases out of 3; a month " \
                              "after any day since 2020, it was higher 98% of the time. A year after, it was higher in " \
                              "2 cases out of 2, against 100% for any day.")
    expect(rows("war_summary").first).to eq("Next session 1 session | +0.2% 67% of 3 | +0.2% 96% | —")
    expect(rows("war_year")).to eq(["Lowest close, middle case | −5.0% 2 cases | 0.0% | —",
                                    "Closed 10% or more under its level | 50% 2 cases | 0% | —",
                                    "Sessions to come back, middle case | 20 2 cases | 0 | —"])
    expect(rows("war_cases").first).to eq("US and Israel strike Iran Dec 6, 2021 · close of Dec 3, 2021 | " \
                                          "0% | +4% | +11% | —")
    expect(rows("war_falls").last).to eq("Al-Qaeda attacks the US May 26, 2020 · close of May 25, 2020 | −10% | 40")
    expect(page).to have_css("figure.ages-chart path.ages-chart-chosen")
    expect(page).to have_text("One event (US and Israel strike Iran) has periods not over yet: they are blank and out of the counts.")
    expect(page).to have_link("RBC Wealth Management", href: WarList::LISTS.fetch("rbc").url)
    expect(page).to have_text("These are share prices only.")
  end

  it "names the events left out, and the cases under way, with their own date", :aggregate_failures do
    dates = seed
    stub_war_list("iran_2026" => { news: dates[500] }, "hamas" => { news: dates[450], on: dates[451], after_close: true },
                  "soleimani" => { news: dates[200], lists: %w[lpl carson] })
    visit "/stocks-after-wars-and-attacks"

    expect(rows("war_cases").second).to start_with("Hamas attacks Israel #{dates[451].strftime('%b %-d, %Y')} · close of " \
                                                   "#{dates[450].strftime('%b %-d, %Y')} |")
    expect(page).to have_text("2 events (Hamas attacks Israel and US and Israel strike Iran) have periods not over yet")
    expect(find_by_id("war_left_out")).to have_text("US strike kills Iranian general Qasem Soleimani, " \
                                                    "#{dates[200].strftime('%b %-d, %Y')}: LPL Research and Carson Investment Research")
  end

  it "tests the gaps against chance once there are enough cases" do
    seed
    stub_const("WarsAndAttacks::CasesService::FEWEST_CASES", 2)
    visit "/stocks-after-wars-and-attacks"

    expect(page).to have_text("A month later, ")
  end

  it "is in French too", :aggregate_failures do
    seed
    visit "/fr/stocks-after-wars-and-attacks"

    expect(page).to have_text("Un mois après une guerre ou une attaque, le S&P 500 était plus haut dans 2 cas sur 3")
    expect(rows("war_falls").last).to eq("Al-Qaïda attaque les États-Unis 26 mai 2020 · clôture du 25 mai 2020 | −10 % | 40")
  end

  context "without prices" do
    it "says there are none" do
      visit "/stocks-after-wars-and-attacks"

      expect(page).to have_text(I18n.t("movers.no_prices"))
    end
  end

  context "in a browser", :js do
    before do
      seed
      accept_cookie_consent
    end

    after { clear_emulated_width }

    def cut_tables
      page.evaluate_script(<<~JS)
        [...document.querySelectorAll(".period-table-container")].filter(e => e.scrollWidth > e.clientWidth).map(e => e.ariaLabel)
      JS
    end

    it "shows every column of every table on a phone, in both languages", :aggregate_failures do
      emulate_width(390)
      visit "/stocks-after-wars-and-attacks"
      expect(page).to have_css("#war_cases")
      expect([cut_tables, page_overflow]).to eq([[], 0])

      emulate_width(320)
      visit "/fr/stocks-after-wars-and-attacks"
      expect(page).to have_css("#war_cases")
      expect([cut_tables, page_overflow]).to eq([[], 0])
    end
  end
end
