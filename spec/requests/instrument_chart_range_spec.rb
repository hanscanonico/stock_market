# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Period of an instrument's chart" do
  include ActiveSupport::Testing::TimeHelpers

  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD") }

  before { travel_to(Time.utc(2026, 12, 23, 20, 15)) }

  def seed(closes) = seed_asset_values(apple, closes.keys.map(&:to_date)) { |_date, i| { close: closes.values[i] } }

  def open_page(**params) = get("/instruments/AAPL", params: params)
  def page = response.parsed_body
  def first_day = JSON.parse(page.at_css("[data-stock-chart-data-value]")["data-stock-chart-data-value"])["labels"].first
  def current = page.css(".returns-strip [aria-current] .returns-label").map(&:text)
  def range_link(label) = page.css("a.returns-cell").find { |cell| cell.at_css(".returns-label").text == label }
  def caption = page.at_css("#chart_caption").text.squish
  def settings = page.at_css("details.chart-settings")
  def chosen(name) = settings.at_css("[name=#{name}]")&.[]("value")

  context "with twelve years of prices" do
    before do
      seed("2014-12-22" => 10.0, "2016-12-22" => 20.0, "2023-12-22" => 50.0, "2025-12-23" => 80.0, "2025-12-31" => 90.0,
           "2026-12-15" => 95.0, "2026-12-22" => 100.0)
    end

    it "opens on a year, from the close its return counts from", :aggregate_failures do
      open_page

      expect(current).to eq(["1Y"])
      expect(range_link("1Y").text.squish).to eq("1Y +25.00%")
      expect(first_day).to eq("2025-12-23")
      expect(caption).to start_with("From $80.00 on Dec 23, 2025 to $100.00 on Dec 22, 2026. Daily closes")
    end

    it "opens on the period of the address, for the chart and its indicators", :aggregate_failures do
      open_page(range: "10y")

      expect(current).to eq(["10Y"])
      expect(first_day).to eq("2016-12-22")
      expect(caption).to start_with("From $20.00 on Dec 22, 2016 to $100.00 on Dec 22, 2026. Daily closes")
      expect(range_link("10Y").at_css(".returns-value").text).to eq("+400.0%")
      expect(page.css(".indicator-picker-row input[name=start_date]").pluck("value").uniq).to eq(["2016-12-22"])
    end

    it "shows every price on request, and the year they start", :aggregate_failures do
      open_page(range: "all")

      expect(current).to eq(["All"])
      expect(range_link("All").text.squish).to eq("All since 2014")
      expect(first_day).to eq("2014-12-22")
      expect(caption).to start_with("From $10.00 on Dec 22, 2014 to $100.00 on Dec 22, 2026: +$90.00 (+900.00%). Daily closes")
    end

    it "keeps the visitor's other choices from one period to the next, but not their dates", :aggregate_failures do
      seed_asset_values(create(:stock, symbol: "MSFT", currency: "USD"), [Date.new(2026, 12, 15), Date.new(2026, 12, 22)])
      open_page(compare_with: "MSFT", start_date: "2026-12-01", end_date: "", commit: "Apply")

      expect(range_link("3Y")["href"]).to eq("/instruments/AAPL?compare_with=MSFT&range=3y")
      expect(range_link("3Y")["rel"]).to eq("nofollow")
    end

    it "gives way to the visitor's own dates", :aggregate_failures do
      open_page(range: "5y", start_date: "2025-12-31")

      expect(current).to be_empty
      expect(first_day).to eq("2025-12-31")
      expect(caption).to start_with("From $90.00 on Dec 31, 2025 to $100.00 on Dec 22, 2026: +$10.00 (+11.11%). Daily closes")
      expect(settings["open"]).to be_present
      expect([chosen("start_date"), chosen("range")]).to eq(["2025-12-31", nil])
    end

    it "leaves the settings open to a visitor who has just cleared them, until the next period", :aggregate_failures do
      open_page(range: "3y", compare_with: "", start_date: "", end_date: "", display_currency: "USD", commit: "Apply")

      expect(current).to eq(["3Y"])
      expect(settings["open"]).to be_present
      expect(range_link("1Y")["href"]).to eq("/instruments/AAPL?display_currency=USD&range=1y")
    end

    it "stays while the visitor compares or converts, with the settings in sight", :aggregate_failures do
      open_page(range: "3y")
      expect(settings["open"]).to be_nil
      expect([chosen("range"), chosen("start_date")]).to eq(["3y", nil])

      seed_asset_values(create(:stock, symbol: "MSFT", currency: "USD"), [Date.new(2026, 12, 15), Date.new(2026, 12, 22)])
      open_page(range: "3y", compare_with: "MSFT")
      expect(current).to eq(["3Y"])
      expect(settings["open"]).to be_present
    end
  end

  context "with a few months of prices" do
    before { seed("2026-10-01" => 80.0, "2026-12-15" => 95.0, "2026-12-22" => 100.0) }

    it "shows them all, and offers the periods they cover", :aggregate_failures do
      open_page

      expect(current).to eq(["All"])
      expect(first_day).to eq("2026-10-01")
      expect(page.css("a.returns-cell .returns-label").map(&:text)).to eq(%w[1W 1M All])
      expect(page.css("span.returns-cell").map { |cell| cell.text.squish }).to include("1Y —")
    end
  end

  context "with a stock that stopped trading two years ago" do
    before { seed("2020-12-22" => 80.0, "2024-12-20" => 95.0) }

    it "shows all its prices, not an empty year" do
      open_page

      expect([current, caption]).to match([["All"], start_with("From $80.00 on Dec 22, 2020 to $95.00 on Dec 20, 2024: +$15.00")])
    end
  end

  context "with a year that has no session yet" do
    before { travel_to(Time.utc(2027, 1, 2, 12)) }

    it "opens the year to date on the finished year", :aggregate_failures do
      seed("2025-12-31" => 80.0, "2026-01-02" => 82.0, "2026-12-31" => 100.0)
      open_page(range: "ytd")

      expect(current).to eq(["2026"])
      expect(first_day).to eq("2025-12-31")
    end
  end

  it "has nothing to offer without a price", :aggregate_failures do
    apple.update!(current_price: nil, current_price_date: nil)
    open_page

    expect(page.at_css(".returns-strip, .chart-settings")).to be_nil
    expect(page.at_css(".chart-missing").text.squish).to eq("We have no price for Apple yet.")
  end
end
