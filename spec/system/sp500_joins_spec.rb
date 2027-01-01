# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Joining the S&P 500" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 3, 2, 22))
    seed_sp500_joins
    stub_const("Charts::JoinGaps::FEWEST", 1)
  end

  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.all("th, td").map { it.text.squish }.join(" | ") }

  it "opens from the list of statistics with the answer, the table beside the members already in, and the list", :aggregate_failures do
    visit "/market-statistics"
    within("main") { click_link "Joining the S&P 500" }

    expect(page).to have_css("h1", text: "What happens to a stock after it joins the S&P 500?")
    expect(page).to have_text("Most of the rise comes before. In the year before it joined, the middle one of 1 new " \
                              "members rose 98%, against 2% on average for the S&P 500. In the year after, it rose " \
                              "0%, and 0% of the new members beat the index, against 50% of the members already in")
    expect(rows(0).first(2)).to eq(["The year before New members | 1 | 100% | +98% | +2% | 100%",
                                    "Members already in, same days | ≈3 | 0% | 0% | 0%"])
    expect(rows(0)[6]).to eq("1 year after New members | 1 | 0% | 0% | +8% | 0%")
    expect(page).to have_text("1 of the 2 companies the index chose since 2008 are missing from the figures: 1 was bought " \
                              "since, and its prices aren't kept here.")
    expect(page).to have_css("figure.sp500-joins-chart path.sp500-joins-chart-middle")
    expect(page).to have_text("At the next session, the 1 new members counted here rose 10.0% on average, and the middle one rose 10.0%")
    expect(page).to have_text("Next Co joins the S&P 500 on Mar 9, 2026 (announced Feb 27, 2026), for its size.")
    expect(rows(1)).to eq(["2025", "ACQ Mar 3, 2025 | Bought since: not priced here",
                           "New Co Jan 6, 2025 in place of Left Co (for its size) | +98% S&P 500 +2% | +10.0% S&P 500 +2.0% | " \
                           "0% S&P 500 +8%"])
    expect(page).to have_link("New Co", href: "/instruments/NEW")
    expect(page).to have_text("not advice, and not a signal to buy on the news")
  end

  it "moves a change from the next ones to the list with the close of its day", :aggregate_failures do
    travel_to(Time.utc(2026, 3, 10, 4))
    create(:stock_value, asset: Asset.find_by(symbol: "SPY"), date: Date.new(2026, 3, 9), close: 110)
    visit "/joining-the-sp-500"

    expect(page).to have_text("S&P has announced no change still to come.")
    expect(rows(1).first(2)).to match(["2026", a_string_starting_with("Next Co Mar 9, 2026")])
  end

  it "is in French too", :aggregate_failures do
    visit "/fr/joining-the-sp-500"

    expect(page).to have_css("h1", text: "Que devient une action après son entrée dans le S&P 500 ?")
    expect(page).to have_text("L'essentiel de la hausse vient avant. L'année précédant son entrée, celle du milieu parmi " \
                              "1 nouveaux membres a pris 98 %, contre 2 %")
    expect(rows(1).last).to eq("New Co 6 janv. 2025 à la place de Left Co (faute de taille) | +98 % S&P 500 +2 % | " \
                               "+10,0 % S&P 500 +2,0 % | 0 % S&P 500 +8 %")
    expect(page).to have_text("Next Co entre dans le S&P 500 le 9 mars 2026 (annoncé le 27 février 2026), faute de taille.")
  end
end
