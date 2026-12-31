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
end
