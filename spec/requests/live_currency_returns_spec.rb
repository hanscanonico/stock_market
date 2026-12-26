# frozen_string_literal: true

require "rails_helper"

RSpec.describe "US stocks in a currency at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:last_close) { Date.new(2026, 12, 22) }

  # A euro is worth $1.25 all along: $100 at the start of each period make 80 euros.
  before do
    travel_to Time.utc(2026, 12, 23, 16)
    seed(:foreign_exchange, "EURUSD=X", 1.25, 1.25, base_currency: "EUR", quote_currency: "USD")
    seed(:foreign_exchange, "USDCAD=X", 1.4, 1.4, base_currency: "USD", quote_currency: "CAD")
    seed(:stock, "NVDA", 100, 150, volume: 1_000)
    seed(:stock, "MSFT", 100, 110, volume: 5_000)
    seed(:stock, "NKE", 100, 60, volume: 9_000)
  end

  def seed(type, symbol, start, close, volume: 0, **)
    asset = create(type, symbol: symbol, name: symbol, currency: "USD", **)
    seed_asset_values(asset, [Date.new(2025, 12, 23), Date.new(2025, 12, 31), last_close]) do |date, _i|
      { close: date == last_close ? close : start, volume: volume }
    end
    asset.refresh_price_cache!
  end

  def new_york(symbol, price) = live_quote(symbol, price: price, previous_close: Asset.find_by_symbol(symbol).current_price.to_f)
  def publish_all = publish(live_quote("EURUSD=X", price: 1.2), new_york("NVDA", 120.0), new_york("MSFT", 132.0), new_york("NKE", 63.0))

  def html = response.parsed_body
  def rows(scope) = scope.css("tr.asset-table-row").map { |row| row.css(".instrument-name span:first-child, td").first(3).map { it.text.squish } }

  def refresh(path)
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  def refreshed
    html.css("turbo-stream").to_h { |stream| [stream["target"], Nokogiri::HTML5.fragment(stream.at_css("template").inner_html, context: "tbody")] }
  end

  it "carries prices and returns on to the current price and rate, in the order of the last close", :aggregate_failures do
    publish_all
    get "/us-stocks-in-euros"

    expect(price_headers).to eq(["Price Live"])
    expect(rows(html)).to eq([["NVDA", "€100.00", "+25.0% +20.0% in $"], ["MSFT", "€110.00", "+37.5% +32.0% in $"],
                              ["NKE", "€52.50", "−34.4% −37.0% in $"]])
    expect(html.at_css("#currency_summary").text.squish)
      .to include("the US dollar has hardly moved against the euro. The median return of these 3 stocks is +10.0% in euros")
      .and end_with("These figures are those of the close of Dec 22, 2026.")
    expect(html.at_css("#currency_note").text.squish)
      .to include("The order is that of the close of Dec 22, 2026.")
      .and end_with("Current prices are converted at the current rate: one US dollar is worth €0.8333.")
    expect(html.at_css("main").text).to include("At the last close, one US dollar was worth €0.8000.", I18n.t("group_returns.ex_dividend"))
  end

  it "marks a converted price with the one in dollars too, so that the exchange rate alone colours nothing" do
    publish(live_quote("EURUSD=X", price: 1.2), new_york("NVDA", 120.0))
    get "/us-stocks-in-euros"

    expect(html.css("#currency_rows [data-price]").map { it.to_h.values_at("data-price-of", "data-price", "data-price-converted") }).to eq([%w[NVDA 120.0 100.0]])
  end

  it "reads a pair that is quoted the other way round" do
    publish(live_quote("USDCAD=X", price: 1.5), new_york("NVDA", 120.0))
    get "/us-stocks-in-canadian-dollars"

    expect(rows(html).first).to eq(["NVDA", "C$180.00 Live", "+28.6% +20.0% in $"])
  end

  it "keeps a stock without a current price at its close and at the rate of that day", :aggregate_failures do
    publish(live_quote("EURUSD=X", price: 1.2), new_york("NVDA", 120.0))
    get "/us-stocks-in-euros"

    expect(html.at_css("th.asset-table-price").text.squish).to eq("Price Close Dec 22")
    expect(rows(html).second).to eq(["MSFT", "€88.00", "+10.0% +10.0% in $"])
  end

  it "converts at the rate of the last close without a current one", :aggregate_failures do
    publish(new_york("NVDA", 120.0))
    get "/us-stocks-in-euros"

    expect(rows(html).first).to eq(["NVDA", "€96.00 Live", "+20.0% +20.0% in $"])
    expect(html.at_css("#currency_note").text).not_to include("current rate")
  end

  it "names no current rate while every stock stands at its close", :aggregate_failures do
    publish(live_quote("EURUSD=X", price: 1.2))
    get "/us-stocks-in-euros"

    expect(rows(html).first).to eq(["NVDA", "€120.00", "+50.0% +50.0% in $"])
    expect(html.at_css("#currency_note").text).not_to include("current rate")
  end

  it "refreshes the rows and the sentence of the period on screen", :aggregate_failures do
    publish_all
    refresh("/fr/live-markets/us-stocks-in-euros?period=year")

    expect(refreshed.keys).to eq(%w[currency_summary currency_note listed_state currency_rows])
    expect(refreshed["listed_state"].text.squish).to eq("En direct")
    expect(rows(refreshed["currency_rows"]).first).to match(["NVDA", /\A100,00.€\z/, /\A\+25,0.% \+20,0.% en \$\z/])
    expect(refreshed["currency_summary"].text.squish).to include("En un an, le dollar américain")
    expect(refreshed["currency_note"].text.squish).to include("un dollar américain vaut")
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
  end

  it "leaves the day that it gives above the prices out of the rows", :aggregate_failures do
    publish(live_quote("EURUSD=X", price: 1.2), new_york("NVDA", 120.0), asked: %w[EURUSD=X NVDA MSFT NKE])

    refresh("/live-markets/us-stocks-in-euros")
    expect(refreshed["listed_state"].text.squish).to eq("Close Dec 22")
    expect(rows(refreshed["currency_rows"]).map(&:second)).to eq(["€100.00 Live", "€88.00", "€48.00"])
  end

  it "gives the day of the session just over in the header, before its closes are stored", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 23)
    publish(live_quote("EURUSD=X", price: 1.2), closing_quote("NVDA", price: 120.0, previous_close: 150.0),
            closing_quote("MSFT", price: 132.0, previous_close: 110.0), closing_quote("NKE", price: 63.0, previous_close: 60.0))
    get "/us-stocks-in-euros"

    expect(price_headers).to eq(["Price Close Dec 23"])
    expect(rows(html).map(&:second)).to eq(["€100.00", "€110.00", "€52.50"])
  end

  it "waits for the prices that lack", :aggregate_failures do
    publish(new_york("NVDA", 120.0))
    refresh("/live-markets/us-stocks-in-euros")

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(contain_exactly("EURUSD=X", "MSFT", "NKE"), day: false).once
    expect(html.css("turbo-stream")).to be_empty
  end

  it "asks for the rate and the first stocks on screen as a browser opens the page", :aggregate_failures do
    stub_const("LiveQuotes::PriceList::MOST", 3)
    get "/fr/us-stocks-in-euros?period=year", headers: { "Sec-Fetch-Dest" => "document" }

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(%w[EURUSD=X NVDA MSFT], day: false).once
    expect(html.at_css("#live_currency_returns")["data-live-quotes-url-value"]).to eq("/fr/live-markets/us-stocks-in-euros?period=year")
  end

  it "knows no other currency" do
    refresh("/live-markets/us-stocks-in-shells")
    expect(response).to have_http_status(:not_found)
  end

  it "keeps the figures of a finished year until the first closes of the next", :aggregate_failures do
    Assets::Value.where(date: last_close).update_all(date: Date.new(2026, 12, 31))
    Asset.find_each(&:refresh_price_cache!)
    travel_to Time.utc(2027, 1, 4, 16)
    publish_all
    get "/us-stocks-in-euros"

    expect(rows(html).first).to eq(["NVDA", "€120.00", "+50.0% +50.0% in $"])
    expect(html.at_css("#currency_note").text.squish).to start_with("At the close of Dec 31, 2026. Prices may be delayed.")
    refresh("/live-markets/us-stocks-in-euros")
    expect(response).to have_http_status(:no_content)
  end

  context "without live prices" do
    before { Flipper.disable(:live_quotes) }

    it "stays on the closes", :aggregate_failures do
      get "/us-stocks-in-euros"

      expect(rows(html).first).to eq(["NVDA", "€120.00", "+50.0% +50.0% in $"])
      expect(html.at_css("#live_currency_returns")).to be_nil
    end
  end
end
