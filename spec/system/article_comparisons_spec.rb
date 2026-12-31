# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The yearly comparison of a guide", :js do
  it "tells the figures of the year pointed at" do
    year_ends = [2021, 2022, 2023].map { |year| Date.new(year, 12, 31) }
    { "SPY" => [100, 110, 99], "EFA" => [100, 95, 114] }.each do |symbol, closes|
      seed_asset_values(create(:etf, symbol: symbol), year_ends) { |_date, i| { close: closes[i] } }
    end
    accept_cookie_consent
    visit "/articles/msci-world-vs-sp-500"

    within(".article-data > .column-chart") do
      find(".column-chart-below").hover
      expect(page).to have_css(".chart-reading", text: "2023 · US −10.0% · Rest of the world +20.0%")
    end
  end

  it "tells the VIX of the year pointed at, and what followed" do
    sessions = (Date.new(2022, 11, 21)..Date.new(2023, 1, 31)).select(&:on_weekday?)
    seed_asset_values(create(:index, symbol: "^VIX"), sessions) { { close: 20 } }
    seed_asset_values(create(:index, symbol: "^GSPC"), sessions) { |_date, i| { close: i.even? ? 100 : 101 } }
    accept_cookie_consent
    visit "/articles/vix-volatility-index"

    within(".article-data > .column-chart") do
      find(".chart-reader-slider", visible: :all).send_keys(:left)
      expect(page).to have_css(".chart-reading", text: "2022 · Average VIX 20.0 · Volatility that followed 15.8")
    end
  end
end
