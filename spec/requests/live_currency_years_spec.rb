# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The S&P 500 in a currency at the current price" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:last_close) { Date.new(2026, 12, 22) }

  before do
    travel_to Time.utc(2026, 12, 23, 16)
    history(:foreign_exchange, "EURUSD=X", [1.25, 1.25, 1.25], base_currency: "EUR", quote_currency: "USD")
    history(:index, "^SP500TR", [100, 120, 132])
    history(:index, "^GSPC", [5000, 6000, 6500])
  end

  def history(type, symbol, closes, **)
    asset = create(type, symbol: symbol, name: symbol, currency: "USD", **)
    seed_asset_values(asset, [Date.new(2024, 12, 31), Date.new(2025, 12, 31), last_close]) { |_date, i| { close: closes[i] } }
    asset.refresh_price_cache!
  end

  # Up 1% since the close.
  def index_quote = live_quote("^GSPC", price: 6565.0, previous_close: 6500.0)

  def html = response.parsed_body
  def this_year = html.at_css("#live_currency_year").text.squish

  def refresh(path)
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  it "carries the running year on to the current price and rate" do
    publish(index_quote, live_quote("EURUSD=X", price: 1.2))
    get "/sp-500-in-euros"

    expect(this_year).to eq("Since the start of 2026, the S&P 500 has returned +15.7% in euros, and +11.1% in US dollars. " \
                            "Live One US dollar is worth €0.8333.")
  end

  it "keeps the rate of the last close without a current one" do
    publish(index_quote)
    get "/sp-500-in-euros"

    expect(this_year).to end_with("+11.1% in euros, and +11.1% in US dollars. Live")
  end

  it "stays on the close while only the rate moves" do
    publish(live_quote("EURUSD=X", price: 1.2))
    get "/sp-500-in-euros"

    expect(this_year).to end_with("+10.0% in euros, and +10.0% in US dollars. At the close of Dec 22, 2026. Prices may be delayed.")
  end

  it "refreshes that sentence alone, once both prices are there", :aggregate_failures do
    publish(index_quote)
    refresh("/live-markets/sp-500-in-euros")
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["EURUSD=X"], day: false).once
    expect(html.css("turbo-stream")).to be_empty

    publish(live_quote("EURUSD=X", price: 1.2))
    refresh("/fr/live-markets/sp-500-in-euros")
    expect(html.css("turbo-stream").sole.to_h).to include("target" => "live_currency_year", "method" => "morph")
    expect(html.at_css("template").inner_html).to include("Depuis le début de 2026").and include("Un dollar américain vaut")
  end

  it "asks for both as a browser opens the page", :aggregate_failures do
    get "/fr/sp-500-in-euros", headers: { "Sec-Fetch-Dest" => "document" }

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(contain_exactly("EURUSD=X", "^GSPC"), day: false).once
    expect(html.at_css("#live_currency_year")["data-live-quotes-url-value"]).to eq("/fr/live-markets/sp-500-in-euros")
  end

  it "has nothing to refresh on the evening the year ends, once its last close is in" do
    Assets::Value.where(date: last_close).update_all(date: Date.new(2026, 12, 31))
    Asset.find_each(&:refresh_price_cache!)
    travel_to Time.utc(2026, 12, 31, 23)

    refresh("/live-markets/sp-500-in-euros")
    expect(response).to have_http_status(:no_content)
  end

  it "has nothing to refresh for a finished year or another currency", :aggregate_failures do
    refresh("/live-markets/sp-500-in-shells")
    expect(response).to have_http_status(:not_found)

    travel_to Time.utc(2027, 1, 4, 16)
    refresh("/live-markets/sp-500-in-euros")
    expect(response).to have_http_status(:no_content)
  end

  context "without live prices" do
    before { Flipper.disable(:live_quotes) }

    it "gives the running year at the last close", :aggregate_failures do
      get "/sp-500-in-euros"

      expect(html.at_css("#live_currency_year")).to be_nil
      expect(html.at_css("main").text.squish).to include("+10.0% in euros, and +10.0% in US dollars. At the close of Dec 22, 2026.")
    end
  end
end
