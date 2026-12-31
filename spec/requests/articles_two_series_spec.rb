# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Guides that compare two series year by year" do
  include ActiveSupport::Testing::TimeHelpers

  # One close at the end of each year from 2021.
  def seed(asset, closes)
    year_ends = closes.each_index.map { |i| Date.new(2021 + i, 12, 31) }
    seed_asset_values(asset, year_ends) { |_date, i| { close: closes[i] } }
  end

  def chart(page, label)
    get page
    response.parsed_body.css(".column-chart").find { |chart| chart.at_css("svg")["aria-label"].include?(label) }
  end

  def keys(chart) = chart.css(".small-chart-legend > span").map(&:text)
  def readings(chart) = JSON.parse(chart["data-chart-reading-points-value"]).map(&:last)

  it "draws the US beside the rest of the world", :aggregate_failures do
    seed(create(:etf, symbol: "SPY"), [100, 110, 99])
    seed(create(:etf, symbol: "EFA"), [100, 95, 114])
    drawn = chart("/articles/msci-world-vs-sp-500", I18n.t("articles.data.yearly_duel.us_and_world.table"))

    expect(keys(drawn)).to eq(["US", "Rest of the world"])
    expect(readings(drawn)).to eq(["2022 · US +10.0% · Rest of the world −5.0%", "2023 · US −10.0% · Rest of the world +20.0%"])
  end

  it "draws the S&P 500 beside its equal-weight version, in French" do
    seed(create(:etf, symbol: "SPY"), [100, 110])
    seed(create(:etf, symbol: "RSP"), [100, 95])
    drawn = chart("/fr/articles/#{Article.find('stock-market-indexes-explained').slug(:fr)}", "Le S&P 500 et sa version équipondérée")

    expect(keys(drawn)).to eq(["S&P 500", "Équipondéré"])
  end

  it "draws a leveraged fund beside three times the plain one", :aggregate_failures do
    seed(create(:etf, symbol: "QQQ"), [100, 110, 99])
    seed(create(:etf, symbol: "TQQQ"), [100, 125, 80])
    drawn = chart("/articles/nasdaq-100-historical-returns", I18n.t("articles.data.leveraged_years.table"))

    expect(keys(drawn)).to eq(["TQQQ", "Three times QQQ"])
    expect(readings(drawn).first).to eq("2022 · TQQQ +25.0% · Three times QQQ +30.0%")
  end

  it "draws the S&P 500 in euros beside dollars, and says which year is not over", :aggregate_failures do
    travel_to Time.utc(2023, 7, 1)
    seed(create(:index, symbol: "^SP500TR"), [100, 110])
    seed(create(:foreign_exchange, symbol: "EURUSD=X"), [1.0, 1.25])
    [["^SP500TR", 121], ["EURUSD=X", 1.25]].each do |symbol, close|
      seed_asset_values(Asset.find_by_symbol(symbol), [Date.new(2023, 6, 30)]) { { close: close } }
    end
    drawn = chart("/articles/sp-500-historical-returns", "annual returns, in euros and in dollars")

    expect(keys(drawn)).to eq(["In euros", "In dollars"])
    expect(readings(drawn)).to eq(["2022 · In euros −12.0% · In dollars +10.0%", "2023 (YTD) · In euros +10.0% · In dollars +10.0%"])
  end
end
