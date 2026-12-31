# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Charts of the guides, year by year" do
  include ActiveSupport::Testing::TimeHelpers

  # One close at the end of each year from 2021.
  def seed(asset, closes)
    year_ends = closes.each_index.map { |i| Date.new(2021 + i, 12, 31) }
    seed_asset_values(asset, year_ends) { |_date, i| { close: closes[i] } }
  end

  def chart(page, title)
    get page
    response.parsed_body.css(".article-data > .column-chart").find { |chart| chart.at_css(".small-chart-title").text == title }
  end

  def keys(chart) = chart.css(".small-chart-legend > span").map(&:text)
  def readings(chart) = JSON.parse(chart["data-chart-reading-points-value"]).map { |*, text| [*text].join.tr("\u00A0\u202F", "  ") }

  it "draws the US beside the rest of the world", :aggregate_failures do
    seed(create(:etf, symbol: "SPY"), [100, 110, 99])
    seed(create(:etf, symbol: "EFA"), [100, 95, 114])
    drawn = chart("/articles/msci-world-vs-sp-500", "Annual returns of US stocks and the rest of the world")

    expect(keys(drawn)).to eq(["US", "Rest of the world"])
    expect(readings(drawn)).to eq(["2022 · US +10.0% · Rest of the world −5.0%", "2023 · US −10.0% · Rest of the world +20.0%"])
    expect(drawn.parent.at_css("[role=region]")["aria-label"]).not_to eq(drawn.at_css("svg")["aria-label"])
  end

  it "draws the S&P 500 beside its equal-weight version, in French", :aggregate_failures do
    seed(create(:etf, symbol: "SPY"), [100, 110])
    seed(create(:etf, symbol: "RSP"), [100, 95])
    drawn = chart(Article.find("stock-market-indexes-explained").path(:fr), "Performances annuelles du S&P 500, pondéré par la taille et équipondéré")

    expect(keys(drawn)).to eq(["S&P 500", "Équipondéré"])
    expect(readings(drawn)).to eq(["2022 · S&P 500 +10,0 % · Équipondéré −5,0 %"])
  end

  it "draws a leveraged fund beside three times the plain one", :aggregate_failures do
    seed(create(:etf, symbol: "QQQ"), [100, 110, 99])
    seed(create(:etf, symbol: "TQQQ"), [100, 125, 75])
    drawn = chart("/articles/nasdaq-100-historical-returns", "Annual returns of TQQQ, and three times QQQ")

    expect(keys(drawn)).to eq(["TQQQ", "Three times QQQ"])
    expect(readings(drawn)).to eq(["2022 · TQQQ +25.0% · Three times QQQ +30.0%", "2023 · TQQQ −40.0% · Three times QQQ −30.0%"])
  end

  it "draws the S&P 500 in dollars beside euros, and says which year is not over", :aggregate_failures do
    travel_to Time.utc(2023, 7, 1)
    seed(create(:index, symbol: "^SP500TR"), [100, 110])
    seed(create(:foreign_exchange, symbol: "EURUSD=X"), [1.0, 1.25])
    [["^SP500TR", 121], ["EURUSD=X", 1.25]].each do |symbol, close|
      seed_asset_values(Asset.find_by_symbol(symbol), [Date.new(2023, 6, 30)]) { { close: close } }
    end
    drawn = chart("/articles/sp-500-historical-returns", "Annual returns in dollars and in euros")

    expect(keys(drawn)).to eq(["In dollars", "In euros"])
    expect(readings(drawn)).to eq(["2022 · In dollars +10.0% · In euros −12.0%", "2023 (YTD) · In dollars +10.0% · In euros +10.0%"])
  end

  it "draws the VIX beside the volatility that followed, and leaves out the mark of a year without any yet", :aggregate_failures do
    travel_to Time.utc(2026, 1, 14)
    sessions = [*(Date.new(2025, 11, 21)..Date.new(2025, 12, 30)), *(Date.new(2026, 1, 2)..Date.new(2026, 1, 10))].select(&:on_weekday?)
    seed_asset_values(create(:index, symbol: "^VIX"), sessions) { { close: 20 } }
    seed_asset_values(create(:index, symbol: "^GSPC"), sessions) { |_date, i| { close: i.even? ? 100 : 101 } }
    drawn = chart("/articles/vix-volatility-index", "Average VIX, and the volatility that followed")

    expect(drawn["class"].split).to include("is-neutral")
    expect(drawn.css(".small-chart-names span").map(&:text)).to eq(["2025"])
    expect(keys(drawn)).to eq(["Average VIX", "Volatility that followed"])
    expect(readings(drawn)).to eq(["2025 · Average VIX 20.0 · Volatility that followed 15.8", "2026 · Average VIX 20.0 · Volatility that followed —"])
    expect(drawn.at_css(".column-chart-marks")["d"].count("M")).to eq(1)
  end

  it "draws the lead of a lump sum in each whole year of starts, over zero or under", :aggregate_failures do
    article = Article.find("lump-sum-vs-dollar-cost-averaging")
    months = Array.new(37) { |i| Date.new(2021, 1, 1) >> i }
    seed_asset_values(create(:index, symbol: "^SP500TR"), months) { |date, _i| { close: date.month == 6 && date.year == 2022 ? 50 : 100 } }

    drawn = chart("/articles/lump-sum-vs-dollar-cost-averaging", "Average lead of the lump sum, by starting year")
    expect(readings(drawn)).to eq(["2021 · −4.2%", "2022 · +4.2%"])
    expect(drawn.parent.css("details li").map { it.text.squish }).to eq(["2022 +4.2%", "2021 −4.2%"])
    expect(drawn.parent.at_css("figcaption.article-data-caption").text).to include("starts from 2021 to 2022")
    expect([drawn.at_css(".column-chart-above"), drawn.at_css(".column-chart-below")].map { it["d"].count("M") }).to eq([1, 1])

    drawn = chart(article.path(:fr), "Avance moyenne de l'investissement en une fois, par année de départ")
    expect(readings(drawn).first).to eq("2021 · −4,2 %")
  end
end
