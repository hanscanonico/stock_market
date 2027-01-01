# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The stock picks of ChatGPT and other AIs" do
  include ActiveSupport::Testing::TimeHelpers

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 3, 2, 22))
    seed_ai_stock_picks
  end

  def rows(id) = all("##{id} tbody tr").map { |row| row.all("th, td").map { it.text.squish }.join(" | ") }

  it "opens from the list of statistics with the answer in three parts, each beside the Nasdaq 100",
     :aggregate_failures do
    visit "/market-statistics"
    within("main") { click_link "ChatGPT's stock picks" }

    expect(page).to have_css("h1", text: "What did the stock picks of ChatGPT and other AIs do next? Not our picks and not advice")
    expect(page).to have_text("Since 2023, journalists have asked ChatGPT which stocks to buy")
    expect(find_by_id("answer").text.squish).to eq(
      "In their first year, on average, they beat the S&P 500 and beat the Nasdaq 100. The 2 lists at least a year old " \
      "made +50% on average, against +5% for the S&P 500 and +10% for the Nasdaq 100. 2 of them beat the S&P 500, and " \
      "2 the Nasdaq 100. Kept until now, on average, they beat the S&P 500 and beat the Nasdaq 100. The 3 lists " \
      "counted made +55% on average, against +3% and +7%. 3 of them are ahead of the S&P 500, and 3 of the Nasdaq 100. " \
      "Bbb Co is on 3 of the 4 lists. Lately, about as many are ahead. Of the 1 list bought three to twelve months ago, " \
      "1 is ahead of the S&P 500 so far, and 1 of the Nasdaq 100, against 2 of 2 after a first year."
    )
    expect(page).to have_text("Pub old alone published 1 of the 3")
    expect(page).to have_text("Beside 1,000 random lists of as many S&P 500 stocks of the same day, 3 of the 3 did better than half of theirs.")
    expect(rows("publishers")).to eq(["Pub old | 1 | +95% | +10% | +20% | 1 | 1", "Pub weighted | 1 | +50% | 0% | 0% | 1 | 1",
                                      "Pub young | 1 | +20% | 0% | 0% | 1 | 1"])
    expect(rows("summary")).to eq(["6 months | 2 | +50% | 0% | 0% | 2 | 2", "1 year | 2 | +50% | +5% | +10% | 2 | 2",
                                   "2 years | 1 | +95% | +10% | +20% | 1 | 1", "Until now | 3 | +55% | +3% | +7% | 3 | 3"])
  end

  it "lists each AI list newest first, with its stocks, the ones not priced, and its article", :aggregate_failures do
    visit "/chatgpt-stock-picks"

    expect(all("[id^=lists-] tbody tr", visible: :all).map { it.text(:all)[/\APub \w+/] }).to eq(["Pub young", "Pub weighted", "Pub old", "Pub waiting"])
    expect(all("details.asset-more > summary").map(&:text)).to eq(["The list of 2024 counted", "The list not counted: too young, or too little of it priced"])
    expect(find_by_id("waiting", visible: :all).text(:all).squish).to include("Bought at the next close")
    within("#weighted") do
      expect(page).to have_text("Aaa Co +50.0% 80% of the list")
      expect(page).to have_text("Gone Co 20% of the list, bought out for cash on Jun 2, 2025, not priced here")
      expect(page).to have_text("1 of its 2 stocks are priced here, and the list is counted with them alone.")
      expect(page).to have_link("Read the article", href: "https://example.com/weighted", visible: :all)
      expect(page).to have_text("ChatGPT, Jan 4, 2025 2 +50% 0% 0%")
    end
    within("#young") do
      expect(page).to have_text("TKO counted for TK, as the article wrote it.")
      expect(page).to have_text("Tko Co +50.0% bought out for cash on Dec 1, 2025, counted at the deal's price since")
    end
    expect(page).to have_link("Aaa Co", href: "/instruments/AAA")
    expect(rows("names").first(2)).to eq(["Bbb Co | 3", "Aaa Co | 2"])
    expect(page).to have_text("3 of the 4 stocks named are priced here; each of the others is named in its list, with why")
    expect(page).to have_text("Last looked for on Jan 1, 2027.")
    expect(page).to have_text("We read the titles of every Finbold and Insider Monkey article since January 2023")
  end

  it "links to Claude's record in the Arena, and back" do
    visit "/chatgpt-stock-picks"
    click_link "its record in the Alpha Arena"
    click_link "What the stock lists journalists got from ChatGPT and other AIs did next"

    expect(page).to have_current_path("/chatgpt-stock-picks")
  end

  it "is in French too", :aggregate_failures do
    visit "/fr/chatgpt-stock-picks"

    expect(page).to have_css("h1", text: "Qu'ont donné les actions choisies par ChatGPT et d'autres IA ? Ni nos choix, ni un conseil")
    expect(page).to have_text("Sur leur première année, en moyenne, elles ont battu le S&P 500 et battu le Nasdaq 100. " \
                              "Les 2 listes qui ont au moins un an ont donné en moyenne +50 %, contre +5 % pour le " \
                              "S&P 500 et +10 % pour le Nasdaq 100.")
    expect(page).to have_text("Depuis peu, elles sont à peu près aussi souvent devant.")
    expect(rows("summary").last).to eq("À ce jour | 3 | +55 % | +3 % | +7 % | 3 | 3")
    expect(page).to have_text("Gone Co 20 % de la liste, rachetée en numéraire le 2 juin 2025, sans cours ici")
  end

  it "says no list has a close after its article yet, before the first one" do
    stub_const("AiStockPicks::LISTS", [ai_pick_list("waiting", "2026-02-27", { "BBB" => 1 })])
    visit "/chatgpt-stock-picks"

    expect(page).to have_text("No list has a close after its article yet.")
  end
end
