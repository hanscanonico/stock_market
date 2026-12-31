# frozen_string_literal: true

require "rails_helper"

RSpec.describe "After an IPO" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 3, 2, 22))
  end

  def seed = seed_ipo_market(listed_as: "Old Times")

  def rows(table) = all("table")[table].all("tbody tr").map { |row| row.all("th, td").map { it.text.squish }.join(" | ") }

  it "opens from the list of statistics on the featured stock, beside the earlier ones", :aggregate_failures do
    seed
    visit "/market-statistics"
    within("main") { click_link "After an IPO" }

    expect(page).to have_text("SpaceX closed its first day, Jan 12, 2026, at $100.00. After 19 sessions, at the close of " \
                              "Feb 6, 2026, it stands at +19.0% from that close, dividends included; an S&P 500 fund (SPY) " \
                              "stands at +#{format('%.1f', ((126.0 / 107) - 1) * 100)}% over the same days. Of 2 earlier stocks, " \
                              "1 had done better at that age, and the middle one stood at +85.5%.")
    expect(page).to have_text("Offer price: $135.00, what buyers in the offering paid.")
    expect(page).to have_css("figure.ipo-chart path.ipo-chart-others")
    expect(rows(0)).to eq(["1 month 21 sessions | 2 | 50% | +94.5% | 50%"])
    expect(page).to have_text("These are companies still known today, so these figures flatter.")
    expect(page).to have_text("Of all 9,195 US IPOs from 1975 to 2021 counted by Jay Ritter")
    expect(rows(1).first(2)).to eq(["Anthropic ANT | Feb 2, 2026 | $83.00 | $50.00 | — | — | — | +32% SPY +3%",
                                    "SpaceX SPCX | Jan 12, 2026 | $135.00 | $100.00 | — | — | — | +19% SPY +18%"])
    expect(rows(1).last).to start_with("Old Co OLD · listed as Old Times | Jan 5, 2026 | $10.00 | $10.00")
    expect(rows(1)[2]).to start_with("Mid Co MID | Jan 6, 2026 | direct listing |")
  end

  it "sets another young stock beside the earlier ones, and sorts the list" do
    seed
    visit "/after-an-ipo"
    select "Anthropic, Feb 2026", from: "Set another new stock beside the earlier ones"
    click_button "Show"

    expect(page).to have_text("Anthropic closed its first day, Feb 2, 2026, at $50.00. After 4 sessions")
    expect(page).to have_text("Of 3 earlier stocks, 1 had done better at that age, and the middle one stood at +4.0%.")

    click_link "Since"

    expect(rows(1).map { it.split(" | ").first }).to eq(["Old Co OLD · listed as Old Times", "Anthropic ANT", "SpaceX SPCX", "Mid Co MID"])
    expect(page).to have_css("th[aria-sort=descending] a[aria-current]", text: "Since")
    expect(page).to have_text("Anthropic closed its first day")
  end

  it "is in French too" do
    seed
    visit "/fr/after-an-ipo"

    expect(page).to have_text("SpaceX a clôturé son premier jour, le 12 janvier 2026, à 100,00 $. Après 19 séances, " \
                              "à la clôture du 6 février 2026, elle en est à +19,0 % depuis cette clôture")
    expect(page).to have_text("Sur 2 actions précédentes, 1 avait fait mieux à cet âge, et celle du milieu en était à +85,5 %.")
  end

  it "is reached from the page of a stock in the list" do
    seed
    visit "/instruments/ANT"
    click_link "Anthropic since its first day on the market, beside other new stocks"

    expect(page).to have_text("Anthropic closed its first day")
  end

  context "without prices" do
    it "says there are none" do
      visit "/after-an-ipo"

      expect(page).to have_text(I18n.t("movers.no_prices"))
    end
  end
end
