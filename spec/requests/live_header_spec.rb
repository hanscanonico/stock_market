# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The index in the header" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 16)
    { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40" }.each do |symbol, name|
      index = create(:index, symbol: symbol, name: name)
      seed_asset_values(index, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, i| { close: 100 + i } }
      index.refresh_price_cache!
    end
  end

  def html = response.parsed_body

  def frame_on(path)
    get path
    html.at_css(".navbar-links > turbo-frame.navbar-index")
  end

  def refresh(path) = get(path, headers: { "Accept" => "text/vnd.turbo-stream.html" })

  it "is a frame that a page loads only where it shows it, and keeps from page to page", :aggregate_failures do
    expect(frame_on("/articles").to_h).to include("src" => "/live-header", "loading" => "lazy", "target" => "_top",
                                                  "id" => "header_index_en", "data-turbo-permanent" => "true")
    expect(frame_on("/fr/articles").to_h).to include("src" => "/fr/live-header", "id" => "header_index_fr")
    expect(RefreshLiveQuotesJob).not_to have_been_enqueued
  end

  it "is left out of the pages that open on its price", :aggregate_failures do
    ["/", "/instruments", "/markets-today", "/instruments/%5EGSPC", "/fr", "/fr/markets-today", "/fr/instruments/%5EFCHI"].each do |path|
      expect(frame_on(path)).to be_nil, "shown on #{path}"
      expect(response).to have_http_status(:ok)
    end
    expect(frame_on("/fr/instruments/%5EGSPC")).to be_present
  end

  it "answers the header's frame, whatever prices are at hand", :aggregate_failures do
    get "/live-header"

    expect(html.at_css("turbo-frame#header_index_en a")["href"]).to eq("/markets-today")
    expect(html.at_css("a").text.squish).to eq("S&P 500 101.00 +1.00% Close Dec 22 Markets today")
    expect(html.at_css(".navbar-index-price")["title"].squish).to eq("Close Dec 22")
    expect(html.at_css("#live_header")["data-live-quotes-url-value"]).to eq("/live-header")
    expect(html.at_css("title")).to be_nil
    expect(response.headers["X-Robots-Tag"]).to eq("noindex")
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["^GSPC"], day: false).once
  end

  it "follows the index of the reader's language, once a minute", :aggregate_failures do
    publish(live_quote("^FCHI", price: 99.99, previous_close: 101.0, zone: "Europe/Paris"))
    refresh("/fr/live-header")

    stream = html.at_css("turbo-stream")
    expect(stream.to_h).to include("target" => "live_header", "action" => "update", "method" => "morph")
    expect(stream.text.squish).to eq("CAC 40 99,99 -1,00 % En direct Marchés du jour")
    expect(response.headers["X-Next-Update"]).to eq("60")
    expect(RefreshLiveQuotesJob).not_to have_been_enqueued
  end

  it "dates a close in sight during a session only", :aggregate_failures do
    refresh("/live-header")
    expect(html.at_css(".text-muted").text.squish).to eq("Close Dec 22")

    travel_to Time.utc(2026, 12, 23, 3)
    refresh("/live-header")
    expect(html.at_css(".text-muted")).to be_nil
    expect(html.at_css(".visually-hidden").text.squish).to eq("Close Dec 22")
  end

  it "asks the source once a minute for all its readers", :aggregate_failures do
    publish(live_quote("^GSPC", price: 102.0, previous_close: 101.0))
    travel 45.seconds
    refresh("/live-header")
    expect(RefreshLiveQuotesJob).not_to have_been_enqueued

    travel 10.seconds
    refresh("/live-header")
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["^GSPC"], day: false).once
  end

  it "holds nothing to refresh without the index", :aggregate_failures do
    Asset.find_by!(symbol: "^GSPC").update!(current_price_date: nil)
    get "/live-header"

    expect(html.at_css("turbo-frame#header_index_en").children.text.strip).to eq("")
    expect(html.at_css("#live_header")).to be_nil
  end

  it "says that its prices are paused" do
    publish(live_quote("^GSPC", price: 102.0, previous_close: 101.0))
    get "/live-header", headers: { "Accept" => "text/vnd.turbo-stream.html", "X-Prices-Paused" => "1" }

    expect(html.at_css("turbo-stream").text.squish).to eq("S&P 500 102.00 +0.99% Paused Markets today")
  end

  it "says that a price is that of the futures before the opening" do
    publish(live_quote("^GSPC", price: 101.0, previous_close: 100.0, at: Time.utc(2026, 12, 22, 21), opens_at: Time.utc(2026, 12, 22, 14, 30),
                                closes_at: Time.utc(2026, 12, 22, 21),
                                extended: extended_hours(:futures, price: 102.01, at: 1.minute.ago, base: 101.0)))
    refresh("/live-header")

    expect(html.at_css("turbo-stream").text.squish).to eq("S&P 500 101.00 +1.00% Futures +1.00% Markets today")
  end

  context "without live prices" do
    before { Flipper.disable(:live_quotes) }

    it "isn't there", :aggregate_failures do
      expect(frame_on("/articles")).to be_nil
      get "/live-header"
      expect(response).to have_http_status(:not_found)
    end
  end
end
