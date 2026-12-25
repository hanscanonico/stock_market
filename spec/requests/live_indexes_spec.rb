# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Where the indexes stand now" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:record_day) { Date.new(2026, 12, 21) }

  # 27 months of history with a fall of 25%, then a record at 12,000 points and a close below it.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    dates = Array.new(27) { |i| Date.new(2024, 10, 1) >> i } + [record_day, record_day + 1]
    { "^GSPC" => "S&P 500", "^FCHI" => "CAC 40" }.each do |symbol, name|
      seed_asset_values(create(:index, symbol: symbol, name: name), dates) { |_date, i| { close: [i == 5 ? 6000 : 8000 + i, 12_000, 11_400][[i - 26, 0].max] } }
    end
  end

  def levels = response.parsed_body.css("[id^=index_now_]").map { |level| level.text.squish }
  def followed = response.parsed_body.at_css("#live_indexes")&.[]("data-live-quotes-url-value")

  def ask(symbols = "^GSPC,^FCHI")
    get live_indexes_path(symbols: symbols), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.css("turbo-stream").map { |stream| stream.at_css("template").text.squish }
  end

  %w[record-highs market-milestones bear-markets stock-market-corrections index-statistics latest-sessions intra-year-declines
     winning-and-losing-streaks].each do |page|
    it "shows them on /#{page}, and asks for their prices", :aggregate_failures do
      get "/#{page}", headers: { "Sec-Fetch-Dest" => "document" }

      expect(levels.first).to eq("11,400.00 Close Dec 22, 2026 ▼ −5.00% 5.0% below the record close of Dec 21, 2026")
      expect(followed).to start_with("/live-indexes?symbols=").and include("%5EGSPC", "%5EFCHI")
      expect(enqueued_jobs.sole["arguments"].first).to contain_exactly("^GSPC", "^FCHI")
    end
  end

  it "follows the current prices, on either side of the record", :aggregate_failures do
    publish(live_quote("^GSPC", price: 12_120.0, previous_close: 11_400.0), live_quote("^FCHI", price: 11_880.0, previous_close: 11_400.0))

    expect(ask).to contain_exactly("12,120.00 Live ▲ +6.32% 1.0% above the record close of Dec 21, 2026",
                                   "11,880.00 Live ▲ +4.21% 1.0% below the record close of Dec 21, 2026")
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
  end

  it "gives no direction to an index that stands where it closed", :aggregate_failures do
    publish(live_quote("^GSPC", price: 11_400.2, previous_close: 11_400.0), live_quote("^FCHI", price: 11_880.0, previous_close: 11_400.0))

    expect(ask).to include("11,400.20 Live 0.00% 5.0% below the record close of Dec 21, 2026")
    expect(response.body.scan(/class="(positive|unchanged)"/).flatten).to contain_exactly("positive", "unchanged")
  end

  it "opens at the current price in French" do
    publish(live_quote("^GSPC", price: 12_000.0, previous_close: 11_400.0), live_quote("^FCHI", price: 11_880.0, previous_close: 11_400.0))
    get "/fr/record-highs"

    expect(levels).to match([/\A11\s880,00 En direct ▲ \+4,21\s% 1,0\s% sous la clôture record du 21 décembre 2026\z/,
                             /\A12\s000,00 En direct ▲ \+5,26\s% Au niveau de la clôture record du 21 décembre 2026\z/])
  end

  it "leaves the page as it is until the prices come" do
    expect(ask).to be_empty
    expect(response.headers["X-Next-Update"]).to eq("1")
  end

  it "says that a price which reads like the record is at the record" do
    publish(live_quote("^GSPC", price: 12_000.0003, previous_close: 11_400.0))

    expect(ask("^GSPC")).to eq(["12,000.00 Live ▲ +5.26% At the record close of Dec 21, 2026"])
  end

  it "writes a coin's price in its currency" do
    seed_asset_values(create(:crypto, symbol: "BTC-USD", currency: "USD"), [record_day]) { { close: 50_000 } }
    publish(live_quote("BTC-USD", price: 49_000.5, previous_close: 50_000.0, zone: "UTC"))

    expect(ask("BTC-USD")).to eq(["$49,000.50 Live ▼ −2.00% 2.0% below the record close of Dec 21, 2026"])
  end

  context "with the last trade after the close" do
    let(:session) { { at: Time.utc(2026, 12, 23, 21), opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 21) } }

    before do
      travel_to(Time.utc(2026, 12, 23, 23))
      seed_asset_values(create(:stock, symbol: "AAPL", currency: "USD"), [record_day]) { { close: 1_200 } }
      publish(live_quote("AAPL", price: 1_100.0, previous_close: 1_000.0, **session,
                                 extended: extended_hours(:after, price: 1_094.5, at: 1.minute.ago)),
              live_quote("^GSPC", price: 11_400.0, previous_close: 11_400.0, **session,
                                  extended: extended_hours(:futures, price: 11_428.5, base: 11_400.0, at: 1.minute.ago, closes_at: 1.day.from_now)))
    end

    it "writes it as the price beside it" do
      expect(ask("AAPL,^GSPC")).to contain_exactly(start_with("$1,100.00 After hours $1,094.50 −0.50% ▲ +10.00%"),
                                                   start_with("11,400.00 Futures +0.25% 0.00%"))
    end

    it "writes it the French way in French" do
      get "/fr/live-indexes?symbols=AAPL,%5EGSPC", headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(response.parsed_body.css("turbo-stream").map { |stream| stream.at_css("template").text.squish })
        .to contain_exactly(match(/\A1\s100,00\s\$ Après la clôture 1\s094,50\s\$ −0,50\s% ▲ \+10,00\s%/),
                            match(/\A11\s400,00 Futures \+0,25\s% 0,00\s%/))
    end
  end

  it "answers for ten symbols at most, and none we don't have", :aggregate_failures do
    symbols = Array.new(12) { |i| create(:stock, symbol: "S#{i}").tap { |asset| seed_asset_values(asset, [record_day]) }.symbol }
    publish(*symbols.map { |symbol| live_quote(symbol, price: 101.0, previous_close: 100.0) })

    expect(ask(symbols.join(",")).size).to eq(10)
    expect(ask("NOPE")).to be_empty
  end

  it "stays at the closes with the switch off", :aggregate_failures do
    Flipper.disable(:live_quotes)
    get "/record-highs"
    expect(levels.first).to start_with("11,400.00 Close Dec 22, 2026")
    expect(followed).to be_nil

    ask
    expect(response).to have_http_status(:not_found)
  end
end
