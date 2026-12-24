# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pages of the days markets traded" do
  include ActiveSupport::Testing::TimeHelpers

  let(:sessions) do
    %w[1957-03-01 1957-03-04 2024-12-30 2024-12-31 2025-01-02 2026-11-06 2026-11-09 2026-11-10].map { |date| Date.iso8601(date) }
  end

  before do
    travel_to(Time.utc(2026, 11, 12, 4))
    [create(:index, symbol: "^GSPC"), create(:stock, symbol: "KO")].each do |asset|
      seed_asset_values(asset, sessions) { |_date, i| { close: 100.0 + i, volume: 1_000_000 } }
      asset.refresh_price_cache!
    end
  end

  def address(path)
    get path
    response.location&.delete_prefix("http://www.example.com")
  end

  it "sends a day without trading to the session before it", :aggregate_failures do
    expect(address("/markets/2025/01/05")).to eq("/markets/2025/01/02")
    expect(address("/fr/markets/2025/01/01")).to eq("/fr/markets/2024/12/31")
  end

  it "sends a session whose closes aren't all in to the current prices", :aggregate_failures do
    expect(address("/markets/2026/11/11")).to eq("/markets-today")
    expect(address("/markets/day?date=2026-11-11")).to eq("/markets-today")

    fund = create(:etf, symbol: "AGG")
    seed_asset_values(fund, [Date.new(2026, 11, 9)]) { { close: 100.0 } }
    fund.refresh_price_cache!
    expect(address("/markets/2026/11/10")).to eq("/markets-today")
    expect(address("/markets/2026/11/09")).to be_nil
  end

  it "has no page for a day that doesn't exist, is still to come, or comes before the S&P 500", :aggregate_failures do
    %w[2026/02/30 2026/11/13 1957/03/03 1957/03/01 2026/11/00 2026/11/32].each do |day|
      get "/markets/#{day}"

      expect(response).to have_http_status(:not_found), day
    end
  end

  it "opens the first and the last session for a date outside of them, or for no date at all", :aggregate_failures do
    expect(address("/markets/day?date=1929-10-29")).to eq("/markets/1957/03/04")
    ["", "?date=", "?date=abc", "?date[]=2025-01-02", "?date=2026-02-30", "?date=#{'9' * 129}"].each do |query|
      expect(address("/markets/day#{query}")).to eq("/markets/2026/11/10"), query
    end
  end

  it "ranks stocks from 2025 on, and leads back to the month from 2019 on", :aggregate_failures do
    get "/markets/2025/01/02"
    expect(response.body).to include("Stocks that rose the most", 'href="/markets/2025/01"')

    get "/markets/2024/12/31"
    expect(response.body).not_to include("Stocks that rose the most")

    get "/markets/1957/03/04"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.css(".asset-breadcrumb")).to be_empty
  end

  it "shows the current prices if there are no closes at all" do
    Assets::Value.delete_all
    Asset.update_all(current_price_date: nil)

    expect(address("/markets/day")).to eq("/markets-today")
  end

  it "keeps a day that has only the S&P 500 out of search engines", :aggregate_failures do
    get "/markets/1957/03/04"
    expect(response.body).to include('<meta name="robots" content="noindex">')
    expect(response.body).not_to include("That is since")

    nasdaq = create(:index, symbol: "^IXIC")
    seed_asset_values(nasdaq, sessions.last(3)) { |_date, i| { close: 200.0 + i } }
    get "/markets/2026/11/09"
    expect(response.body).not_to include("noindex")
    expect(response.body).to include("See the day&#39;s changes: US stocks.")
  end
end
