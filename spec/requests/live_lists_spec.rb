# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Live prices in lists" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 20, 15)
    %w[AAPL MSFT NVDA TSLA].each do |symbol|
      create(:stock, symbol: symbol, currency: "USD", current_price: 100, daily_change_percent: 1.5, current_price_date: Date.new(2026, 12, 22))
    end
  end

  def rows
    response.parsed_body.css(".asset-table-row").map do |row|
      [row.at_css(".asset-table-symbol .row-link").text, *row.css(".asset-table-price, .asset-table-change").map { it.text.squish }]
    end
  end

  def updates(path)
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.css("turbo-stream").to_h do |stream|
      [stream["targets"][/\A\[id\$=(.+)\]\z/, 1], stream.at_css("template").inner_html.gsub(/<[^>]+>/, " ").squish]
    end
  end

  def followed_symbols
    address = response.parsed_body.at_css("#live_list")&.[]("data-live-quotes-url-value")
    address && Rack::Utils.parse_query(URI(address).query)["symbols"].split(",")
  end

  describe "the asset list" do
    before do
      publish(live_quote("AAPL", price: 102.5), live_quote("MSFT", price: 97.0, at: 10.minutes.ago),
              live_quote("NVDA", price: 101.0, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago))
    end

    it "says of each price whether it is live, delayed or a daily close", :aggregate_failures do
      get "/instruments"

      expect(rows).to eq([["AAPL", "$102.50 Live", "▲ +2.50%"], ["MSFT", "$97.00 Delayed", "▼ -3.00%"],
                          ["NVDA", "$101.00 Close Dec 23, 2026", "▲ +1.00%"], ["TSLA", "$100.00 Close Dec 22, 2026", "▲ +1.50%"]])
      expect(followed_symbols).to eq(%w[AAPL MSFT NVDA TSLA])
      expect(response.body).to include("Prices follow the markets while they are open.")
    end

    it "keeps daily closes once ranked by their change", :aggregate_failures do
      get "/instruments?sort=rises"

      expect(rows.map(&:second)).to all(eq("$100.00 Close Dec 22, 2026"))
      expect(followed_symbols).to be_nil
      expect(response.body).to include("Prices are daily closes")
    end

    it "keeps daily closes with the feature switched off", :aggregate_failures do
      Flipper.disable(:live_quotes)
      get "/instruments"

      expect(rows.map(&:second)).to all(eq("$100.00 Close Dec 22, 2026"))
      expect(followed_symbols).to be_nil
      expect(response.body).to include("Prices are daily closes")
    end
  end

  it "follows a member's own watchlist, in their order", :aggregate_failures do
    user = create(:user)
    %w[TSLA AAPL].each { |symbol| create(:watchlist_item, user: user, asset: Asset.find_by_symbol(symbol)) }
    publish(live_quote("AAPL", price: 102.5))
    login_as(user, scope: :user)
    get "/watchlist"

    expect(rows.map { |symbol, price, _| [symbol, price] })
      .to eq([["TSLA", "$100.00 Close Dec 22, 2026"], ["AAPL", "$102.50 Live"]])
    expect(followed_symbols).to eq(%w[TSLA AAPL])
  end

  describe "the answer to a list" do
    it "updates the price and the change of the assets that have one", :aggregate_failures do
      apple = Asset.find_by_symbol("AAPL")
      publish(live_quote("AAPL", price: 102.5), live_quote("MSFT"))

      expect(updates("/fr/live-prices?symbols=AAPL,TSLA"))
        .to eq("live_price_asset_#{apple.id}" => "$102.50 En direct", "live_change_asset_#{apple.id}" => "▲ +2.50%")
      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["TSLA"], day: false).once
      expect(response.headers).to include("X-Next-Update" => "1", "X-Robots-Tag" => "noindex")
    end

    it "gives the last known price while a newer one is fetched", :aggregate_failures do
      publish(live_quote("AAPL", price: 102.5))
      travel 1.minute

      expect(updates("/live-prices?symbols=AAPL").values).to eq(["$102.50 Live", "▲ +2.50%"])
      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["AAPL"], day: false)
    end

    it "goes back to the daily close once it covers the session", :aggregate_failures do
      apple = Asset.find_by_symbol("AAPL")
      publish(live_quote("AAPL", price: 102.5))
      apple.update!(current_price: 104.5, current_price_date: Date.new(2026, 12, 23), daily_change_percent: 4.5)

      expect(updates("/live-prices?symbols=AAPL"))
        .to eq("live_price_asset_#{apple.id}" => "$104.50 Close Dec 23, 2026", "live_change_asset_#{apple.id}" => "▲ +4.50%")

      travel 1.hour
      expect(updates("/live-prices?symbols=AAPL")).to be_empty
      expect(response.headers["X-Next-Update"]).to eq("1")
    end

    {
      "while requests are paused" => -> { LiveQuotes::Board.pause(15.minutes) },
      "and the source gives no price any more" => -> { publish(asked: %w[AAPL]) }
    }.each do |moment, without_a_price|
      it "goes back to the daily close once its quote is forgotten #{moment}" do
        publish(live_quote("AAPL", price: 102.5))
        travel 1.hour
        instance_exec(&without_a_price)

        expect(updates("/live-prices?symbols=AAPL").values).to eq(["$100.00 Close Dec 22, 2026", "▲ +1.50%"])
      end
    end

    it "waits for the prices on their way to redraw the rows that have none", :aggregate_failures do
      publish(asked: %w[AAPL])
      expect(updates("/live-prices?symbols=AAPL,TSLA")).to be_empty

      publish(live_quote("TSLA"))
      expect(updates("/live-prices?symbols=AAPL,TSLA").values).to contain_exactly("$100.00 Close Dec 22, 2026", "▲ +1.50%", "$110.00 Live", "▲ +10.00%")
    end

    it "is asked for again at once if prices came during the request", :aggregate_failures do
      allow(RefreshLiveQuotesJob).to receive(:perform_later) { publish(live_quote("AAPL"), live_quote("TSLA")) }

      expect(updates("/live-prices?symbols=AAPL,TSLA")).to be_empty
      expect(response.headers["X-Next-Update"]).to eq("1")
    end

    it "updates every asset that has a price" do
      publish(live_quote("AAPL"), live_quote("TSLA"))
      ids = Asset.where(symbol: %w[AAPL TSLA]).ids

      expect(updates("/live-prices?symbols=AAPL,TSLA").keys)
        .to match_array(ids.flat_map { |id| ["live_price_asset_#{id}", "live_change_asset_#{id}"] })
    end

    it "is asked for every thirty seconds, half as often as a single price" do
      publish(live_quote("AAPL"))
      updates("/live-prices?symbols=AAPL")

      expect(response.headers["X-Next-Update"]).to eq("30")
    end

    it "doesn't hurry for a symbol the source doesn't know", :aggregate_failures do
      publish(live_quote("AAPL"), asked: %w[AAPL TSLA])
      updates("/live-prices?symbols=AAPL,TSLA")

      expect(RefreshLiveQuotesJob).not_to have_been_enqueued
      expect(response.headers["X-Next-Update"]).to eq("30")
    end

    it "follows forty assets at most", :aggregate_failures do
      symbols = Array.new(41) { |i| create(:stock, symbol: format("ZZ%02d", i), currency: "USD").symbol }
      updates("/live-prices?symbols=#{symbols.join(',')}")
      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(match_array(symbols.first(40)), day: false)

      get "/instruments?items=100&search=ZZ"
      expect(followed_symbols.size).to eq(40)
    end

    it "stops for assets we don't have", :aggregate_failures do
      expect(updates("/live-prices?symbols=NOPE")).to be_empty
      expect(response.headers["X-Next-Update"]).to eq("")
      expect(RefreshLiveQuotesJob).not_to have_been_enqueued
    end

    it "refuses a request without symbols" do
      updates("/live-prices")

      expect(response).to have_http_status(:bad_request)
    end
  end
end
