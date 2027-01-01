# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The stock picks of ChatGPT, Grok and Claude" do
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

    expect(page).to have_css("h1", text: "What did the stock picks of ChatGPT, Grok and Claude do next? Not our picks and not advice")
    expect(find_by_id("answer").text.squish).to eq(
      "At first, they beat the S&P 500. The 2 lists at least a year old made +50% on average in their first year, " \
      "against +5% for the S&P 500 and +10% for the Nasdaq 100. 2 of them beat the S&P 500, and 2 the Nasdaq 100. " \
      "They mostly held the large technology stocks everybody knew. Bbb Co is on 3 of the 4 lists. Kept until now, " \
      "the lists made +55% on average, against +3% for the S&P 500 and +7% for the Nasdaq 100. A Nasdaq 100 fund, the " \
      "largest technology companies in one fund, did less well. " \
      "Lately, as many are ahead. Of the 1 list bought in the last twelve months, 1 is ahead of the S&P 500 so far, " \
      "and 1 of the Nasdaq 100."
    )
    expect(page).to have_text("Beside 1,000 random lists of as many stocks from the S&P 500 of the same day, 3 of 3 did better than half.")
    expect(rows("summary")).to eq(["6 months | 2 | +50% | 0% | 0% | 2 | 2", "1 year | 2 | +50% | +5% | +10% | 2 | 2",
                                   "2 years | 1 | +95% | +10% | +20% | 1 | 1", "Until now | 3 | +55% | +3% | +7% | 3 | 3"])
  end

  it "lists each AI list newest first, with its stocks, the ones not priced, and its article", :aggregate_failures do
    visit "/chatgpt-stock-picks"

    expect(rows("lists").map { it.split(" | ").first(1).first[/\APub \w+/] }).to eq(["Pub waiting", "Pub young", "Pub weighted", "Pub old"])
    within("#waiting") { expect(page).to have_text("Bought at the next close") }
    within("#weighted") do
      expect(page).to have_text("Aaa Co +50.0% 75% of the list")
      expect(page).to have_text("Gone Co 25% of the list, bought out for cash on Jun 2, 2025, not priced here")
      expect(page).to have_text("1 of its 2 stocks are priced here, and the list is counted with them alone.")
      expect(page).to have_link("Read the article", href: "https://example.com/weighted", visible: :all)
      expect(page).to have_text("ChatGPT, Jan 4, 2025 +50% 0% 0%")
    end
    within("#young") do
      expect(page).to have_text("TKO counted for TK, as the article wrote it.")
      expect(page).to have_text("Tko Co +50.0% bought out for cash on Dec 1, 2025, counted at the deal's price since")
    end
    expect(page).to have_link("Aaa Co", href: "/instruments/AAA")
    expect(rows("names").first(2)).to eq(["Bbb Co | 3", "Aaa Co | 2"])
    expect(page).to have_text("3 of the 4 stocks named are priced here.")
    expect(page).to have_text("Last looked for on Jan 1, 2027.")
  end

  it "links to Claude's record in the Arena, and back" do
    visit "/chatgpt-stock-picks"
    click_link "its record in the Alpha Arena"
    click_link "What the stock lists journalists got from ChatGPT, Grok and Claude did next"

    expect(page).to have_current_path("/chatgpt-stock-picks")
  end

  it "is in French too", :aggregate_failures do
    visit "/fr/chatgpt-stock-picks"

    expect(page).to have_css("h1", text: "Qu'ont donné les actions choisies par ChatGPT, Grok et Claude ? Ni nos choix, ni un conseil")
    expect(page).to have_text("D'abord, elles ont battu le S&P 500. Les 2 listes qui ont au moins un an ont donné en " \
                              "moyenne +50 % la première année, contre +5 % pour le S&P 500 et +10 % pour le Nasdaq 100.")
    expect(page).to have_text("Depuis un an, elles restent aussi souvent devant. Sur les 1 liste achetées")
    expect(rows("summary").last).to eq("À ce jour | 3 | +55 % | +3 % | +7 % | 3 | 3")
    expect(page).to have_text("Gone Co 25 % de la liste, rachetée en numéraire le 2 juin 2025, sans cours ici")
  end

  it "says no list has a close after its article yet, before the first one" do
    stub_const("AiStockPicks::LISTS", [ai_pick_list("waiting", "2026-02-27", { "BBB" => 1 })])
    visit "/chatgpt-stock-picks"

    expect(page).to have_text("No list has a close after its article yet.")
  end
end
