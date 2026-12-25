# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Periods under way at the current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  # Up 20% since the end of 2024, 2025 and October, and 50% since the end of September.
  def seed(symbol: "^GSPC", name: "S&P 500", last: Date.new(2026, 12, 22))
    september = Date.new(2026, 9, 1).all_month
    closes = (Date.new(2022, 1, 3)..last).select(&:on_weekday?).index_with { |day| september.cover?(day) ? 80 : 100 }
    closes[last] = 120
    seed_asset_values(create(:index, symbol: symbol, name: name), closes.keys) { |day, _i| { open: closes[day], close: closes[day] } }
    Asset.find_by!(symbol: symbol).refresh_price_cache!
  end

  def quote(price, symbol: "^GSPC", **) = publish(live_quote(symbol, price: price, previous_close: 120.0, **))

  def refreshed(study)
    get live_index_study_path(study), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    streams = response.parsed_body.css("turbo-stream").select { |stream| stream["target"].start_with?("study_now_") }
    streams.map { |stream| stream.at_css("template").text.squish }
  end

  def shown(path)
    get path
    response.parsed_body.at_css("[id^=study_now_]").text.squish
  end

  it "carries each period on to the current price", :aggregate_failures do
    seed
    quote(126.0)

    expect(refreshed("presidents")).to eq(["Donald Trump, in office since Jan 20, 2025: +26.0%, at the current price."])
    expect(refreshed("half_years")).to eq(["From November 2026 to April 2027: +26.0%, at the current price."])
    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the current price."])
    expect(refreshed("presidential_cycles")).to eq(["The S&P 500 is at +26.0% for 2026, at the current price."])
  end

  it "opens at the last close, asks for the price, and shows where the index stands", :aggregate_failures do
    seed
    get "/returns-by-quarter", headers: { "Sec-Fetch-Dest" => "document" }

    page = response.parsed_body
    expect(page.at_css("[id^=study_now_]").text.squish).to eq("Q4 2026: +50.0%, at the close of Dec 22, 2026.")
    expect(page.at_css("[id^=index_now_]").text.squish).to start_with("120.00 Close Dec 22, 2026")
    expect(page.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-indexes/quarters")
    expect(enqueued_jobs.sole["arguments"].first).to eq(["^GSPC"])
  end

  it "dates the last price of a session that is over" do
    seed
    quote(126.0, opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 16))

    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the close of Dec 23, 2026."])
  end

  it "leaves the first session of the next period out", :aggregate_failures do
    seed(last: Date.new(2026, 12, 31))
    travel_to(Time.utc(2027, 1, 4, 17))
    quote(126.0)

    expect(refreshed("quarters")).to eq(["Q4 2026: +50.0%, at the close of Dec 31, 2026."])
    expect(refreshed("half_years")).to eq(["From November 2026 to April 2027: +26.0%, at the current price."])
  end

  it "counts the last session of a period", :aggregate_failures do
    seed(last: Date.new(2026, 12, 30))
    travel_to(Time.utc(2026, 12, 31, 17))
    quote(126.0)

    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the current price."])
    expect(refreshed("presidential_cycles")).to eq(["The S&P 500 is at +26.0% for 2026, at the current price."])
  end

  it "counts a half-year to the end of its last month", :aggregate_failures do
    seed(last: Date.new(2027, 4, 29))
    travel_to(Time.utc(2027, 4, 30, 17))
    quote(126.0)
    expect(refreshed("half_years")).to eq(["From November 2026 to April 2027: +26.0%, at the current price."])

    travel_to(Time.utc(2027, 5, 3, 17))
    quote(126.0)
    expect(refreshed("half_years")).to eq(["From November 2026 to April 2027: +20.0%, at the close of Apr 29, 2027."])
  end

  it "follows the price past a session whose close is missing" do
    seed(last: Date.new(2026, 12, 21))
    publish(live_quote("^GSPC", price: 126.0, previous_close: 150.0))

    expect(refreshed("quarters")).to eq(["Q4 2026: +57.5%, at the current price."])
  end

  it "never multiplies a change by the price of a newer close" do
    seed
    index = Asset.find_by!(symbol: "^GSPC")
    index.update_column(:last_synced_at, 1.hour.ago)
    get "/returns-by-quarter"
    seed_asset_values(index, [Date.new(2026, 12, 23)]) { { open: 132, close: 132 } }
    index.refresh_price_cache!
    travel_to(Time.utc(2026, 12, 24, 16))
    quote(132.0)

    expect(shown("/returns-by-quarter")).to eq("Q4 2026: +50.0%, at the close of Dec 22, 2026.")
  end

  it "speaks French", :aggregate_failures do
    seed(symbol: "^FCHI", name: "CAC 40")
    quote(126.0, symbol: "^FCHI")

    expect(shown("/fr/sell-in-may")).to eq("De novembre 2026 à avril 2027 : +26,0 %, au cours actuel.")
    expect(shown("/fr/returns-by-quarter")).to eq("T4 2026 : +57,5 %, au cours actuel.")
  end

  it "stays on the closes with the switch off", :aggregate_failures do
    seed
    quote(126.0)
    Flipper.disable(:live_quotes)

    expect(shown("/stocks-by-president")).to eq("Donald Trump, in office since Jan 20, 2025: +20.0%, at the close of Dec 22, 2026.")
    expect(response.parsed_body.at_css("#live_indexes")).to be_nil
  end
end
