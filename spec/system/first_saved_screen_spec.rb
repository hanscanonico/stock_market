# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saved searches, from the first one" do
  let(:user) { create(:user) }

  before do
    driven_by(:rack_test)
    login_as(user, scope: :user)
  end

  context "with none yet" do
    let(:session_date) { Date.new(2026, 12, 24) }

    before do
      found = Array.new(14) { |i| Screeners::ReadyScreensService::Match.new(symbol: "S#{i}", name: "Stock #{i}", value: 20.0 + i) }
      result = Screeners::ReadyScreensService::Result.new(session_date: session_date, matches: { "oversold-stocks" => found })
      allow(Screeners::ReadyScreensService).to receive(:call).and_return(result)
      visit saved_screeners_path
    end

    it "offers the four ready-made ones, with what each finds", :aggregate_failures do
      expect(page).to have_text("You have no saved search. Here are four to start from.")
      within("li", text: "Oversold stocks: RSI below 30") do
        expect(page).to have_text("14 US stocks at the last close:").and have_link("S11").and have_text("and 2 more")
        expect(page).to have_no_link("S12").and have_link("See the list", href: "/screeners/oversold-stocks")
      end
      expect(find("li", text: "Overbought stocks: RSI above 70")).to have_text("No US stock at the last close.")
      expect(page).to have_css("form[data-analytics-event-value=saved_screener_created]", count: 4)
      expect(page).to have_text("Daily new-match emails are a Pro feature.")
    end

    it "saves one at a press" do
      within("li", text: "Overbought stocks") { click_button "Save this search" }
      expect(page).to have_css(".saved-screen", count: 1, text: /\AOverbought stocks\s+RSI \(14\) is above 70[[:space:]]· Stocks\s+Not run yet\. The first/)
    end

    it "says a price that crosses its average from the side of the price" do
      within("li", text: "Stocks that just rose above their 200-day average") { click_button "Save this search" }
      expect(page).to have_css(".saved-screen", count: 1, text: /\AStocks that rose above their 200-day average\s+Price \(close\) crosses above SMA \(200\)/)
    end

    context "before the first prices" do
      let(:session_date) { nil }

      it "says nothing about what they find" do
        expect(page).to have_button("Save this search", count: 4).and have_no_text("at the last close")
      end
    end
  end

  context "with some" do
    let(:user) { create(:user, :pro) }

    it "says what each found on its last run", :aggregate_failures do
      { "None" => 0, "Single" => 1, "Several" => 6 }.each do |name, count|
        create(:saved_screener, user: user, name: name, last_run_at: 8.hours.ago, last_match_count: count)
      end
      visit saved_screeners_path

      expect(find(".saved-screen", text: "None")).to have_text("No match on the last run, about 8 hours ago")
      expect(find(".saved-screen", text: "Single")).to have_text("1 match on the last run")
      expect(find(".saved-screen", text: "Several")).to have_text("6 matches on the last run")
    end

    it "expects no first run of one that is paused or that can't be read" do
      create(:saved_screener, user: user, active: false)
      create(:saved_screener, user: user, created_at: 3.days.ago)
      visit saved_screeners_path

      expect(page).to have_text("Not run yet", count: 2).and have_no_text("The first run is within a day")
    end

    it "promises no email once Pro has ended", :aggregate_failures do
      create(:saved_screener, :notifying, user: user)
      visit saved_screeners_path
      expect(page).to have_text("New matches by email, once a day").and have_no_text("are a Pro feature")

      user.update!(plan: :free)
      visit saved_screeners_path
      expect(page).to have_no_text("New matches by email, once a day").and have_link("Email me new matches — Pro")
    end
  end
end
