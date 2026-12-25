# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Trail of the pages that sit below another one" do
  include ActiveSupport::Testing::TimeHelpers

  let(:crash) { Date.new(2025, 4, 8) } # a stock that never fell has no page of its falls
  let(:homes) { { "" => "/", "/fr" => "/fr" } }

  before do
    travel_to(Time.utc(2026, 12, 22, 9))
    sessions = (Date.new(2024, 11, 29)..Date.new(2026, 12, 21)).select(&:on_weekday?)
    { stock: %w[AAPL MSFT MC.PA], index: %w[^GSPC ^SP500TR ^FCHI], etf: %w[VOO CAC.PA] }.each do |type, symbols|
      symbols.each { |symbol| seed_asset_values(create(type, symbol: symbol), sessions) { |date, i| { close: date == crash ? 50.0 : 100.0 + i } } }
    end
  end

  # Methods, because an example reads one answer after another.
  def html = response.parsed_body

  def trail
    lists = html.css("script[type='application/ld+json']").map { |script| JSON.parse(script.text) }
    lists.select { |schema| schema["@type"] == "BreadcrumbList" }.sole["itemListElement"]
  end

  {
    "/drawdowns/AAPL" => "/stock-market-corrections",
    "/best-and-worst-days/AAPL" => "/best-and-worst-days",
    "/compare/aapl-vs-msft" => "/compare",
    "/stocks/magnificent-seven" => "/stocks",
    "/etfs/dividend" => "/etfs",
    "/cac-40-stocks/2025" => "/cac-40-stocks",
    "/cac-40-stocks/2025/11" => "/cac-40-stocks",
    "/cac-40-stocks/2025/q3" => "/cac-40-stocks",
    "/largest-etfs/2025" => "/largest-etfs",
    "/largest-etfs/2025/11" => "/largest-etfs",
    "/largest-etfs/2025/q3" => "/largest-etfs",
    "/best-performing-stocks/2025" => "/best-performing-stocks",
    "/best-performing-stocks/2025/11" => "/best-performing-stocks",
    "/best-performing-stocks/2025/q3" => "/best-performing-stocks",
    "/markets/2025/11" => "/markets/2025",
    "/markets/2025/q3" => "/markets/2025",
    "/markets/2025/11/20" => "/markets/2025/11",
    "/biggest-stock-moves/2025" => "/biggest-stock-moves"
  }.each do |path, above|
    it "leads from #{path} to the page above, on screen and for search engines, in both languages", :aggregate_failures do
      homes.each do |locale, home|
        get "#{locale}#{path}"

        expect(response).to have_http_status(:ok)
        expect(html.at_css("a.asset-breadcrumb + h1.mt-4").text).to eq(trail.last["name"])
        expect(html.at_css("a.asset-breadcrumb")["href"]).to eq("#{locale}#{above}")
        expect(trail.map { |step| step["item"]&.delete_prefix("https://vantage-ledger.com") }).to eq([home, "#{locale}#{above}", nil])
      end
    end
  end

  it "keeps the larger heading of a comparison" do
    get "/compare/aapl-vs-msft"

    expect(html.at_css("h1.text-3xl").text).to eq("AAPL vs MSFT")
  end
end
