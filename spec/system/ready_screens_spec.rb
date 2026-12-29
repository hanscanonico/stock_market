# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Ready-made screens" do
  include ActiveSupport::Testing::TimeHelpers

  let(:session_date) { Date.new(2026, 12, 18) }

  before do
    driven_by(:rack_test)
    travel_to(Time.utc(2026, 12, 19, 9))
  end

  def stock_drifting(symbol, step)
    dates = Array.new(40) { |i| session_date - (39 - i) }
    seed_asset_values(create(:stock, symbol: symbol, name: "#{symbol} Inc."), dates) { |_date, i| { close: 100.0 + (step * i) } }
  end

  context "with stocks past both thresholds" do
    before do
      7.times { |i| stock_drifting("DOWN#{i}", -1.0) }
      stock_drifting("UP", 1.0)
    end

    it "shows a visitor the first matches and leads to the full list", :aggregate_failures do
      visit screeners_path

      expect(page).to have_css("h1", text: "Find stocks by what their price just did").and have_text("not the whole market")
      expect(page).to have_text("7 of the 8 we check, at the close of Dec 18, 2026.").and have_css("tbody tr", count: 6)
      expect(page).to have_css(".choice-card-choices", text: "kept falling 7 kept rising 1 just rose above", normalize_ws: true)
      click_link "See all 7"

      expect(page).to have_current_path("/screeners/oversold-stocks")
      expect(page).to have_css("h1", text: "Oversold stocks: RSI below 30").and have_css("tbody tr", count: 7)
      expect(page).to have_text("US stocks at the close of Dec 18, 2026")
      expect(page).to have_text("Want another condition? A free account scans stocks, ETFs, crypto and more with any indicator, 5 times a day.")

      click_link "kept rising"
      expect(page).to have_css("h1", text: "Overbought stocks: RSI above 70")
      click_link "← Find stocks"
      expect(page).to have_current_path(screeners_path)
    end

    it "lists a match whose daily change is unknown" do
      Asset.find_by_symbol("UP").update!(daily_change_percent: nil)
      visit "/screeners/overbought-stocks"

      expect(page).to have_css("tbody tr", count: 1, text: "UP")
    end

    it "leads from a match to its chart" do
      visit "/screeners/overbought-stocks"
      click_link "UP"

      expect(page).to have_current_path(instrument_path("UP"))
    end

    it "opens the same condition in the screener for a member", :aggregate_failures do
      login_as(create(:user), scope: :user)
      visit "/screeners/oversold-stocks"
      expect(page).to have_no_link("Sign up for free")
      click_link "Change this search"

      expect(page).to have_css(".screener-results tbody tr", count: 7)
      expect(page).to have_field("Value", with: "30")
    end

    it "reads in French" do
      visit "/fr/screeners/oversold-stocks"

      expect(page).to have_css("h1", text: "Actions survendues : RSI sous 30")
        .and have_text("7 actions ont clôturé avec un RSI à 14 jours sous 30")
    end
  end

  it "opens a member's scan on the stocks that crossed their 200-day average", :aggregate_failures do
    seed_average_crossing(create(:stock, symbol: "ROSE"), before: 99, last: 104, on: session_date)
    seed_average_crossing(create(:stock, symbol: "FELL"), before: 101, last: 97, on: session_date)
    login_as(create(:user), scope: :user)
    { "above" => "ROSE", "below" => "FELL" }.each do |side, symbol|
      visit "/screeners/stocks-crossing-#{side}-200-day-moving-average"
      expect(page).to have_css("tbody tr", count: 1, text: symbol)
      click_link "Change this search"
      expect(page).to have_css(".screener-results tbody tr", count: 1, text: symbol)
    end
  end

  it "says so on a day with no match" do
    stock_drifting("UP", 1.0)
    visit "/screeners/oversold-stocks"

    expect(page).to have_text("No stock closed with a 14-day RSI below 30.").and have_no_css("table")
  end

  it "says so before the first prices", :aggregate_failures do
    ["/screeners", "/screeners/oversold-stocks"].each do |path|
      visit path
      expect(page).to have_text("No closing prices yet.").and have_no_text("No stock closed")
    end
  end
end
