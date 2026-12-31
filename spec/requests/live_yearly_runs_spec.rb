# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stocks up every year at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 16)
    seed("CTAS", 120)
    seed("TJX", 95)
  end

  # Eight rising years, the last one to 100.
  def seed(symbol, close, on: Date.new(2026, 12, 22), currency: "USD")
    stock = create(:stock, symbol: symbol, name: symbol, currency: currency)
    dates = (2017..2025).map { |year| Date.new(year + 1).prev_weekday }
    seed_asset_values(stock, [*dates, on]) { |date, i| { close: date == on ? close : 92 + i } }
    stock.refresh_price_cache!
  end

  def html = response.parsed_body
  def rows(scope = html) = scope.css("#us tbody tr").map { |row| [row.at_css("td"), row.css("td").last].map { it.text.squish } }

  def refresh = get("/live-markets/stocks-up-every-year", headers: { "Accept" => "text/vnd.turbo-stream.html" })

  it "carries this year's change on to the current price", :aggregate_failures do
    publish(live_quote("CTAS", price: 126.0, previous_close: 120.0), live_quote("TJX", price: 102.0, previous_close: 95.0))
    get "/stocks-up-every-year"

    expect(price_headers("#us")).to eq(["Price Live"])
    expect(rows).to eq([["$126.00", "+26.0%"], ["$102.00", "+2.0%"]])
    expect(html.at_css("#live_yearly_runs")["data-live-quotes-url-value"]).to eq("/live-markets/stocks-up-every-year")
    expect(html.at_css("#live_yearly_runs").text.scan("On the day a dividend comes off a price").size).to eq(1)
  end

  it "sends the tables again once every price is in", :aggregate_failures do
    publish(live_quote("CTAS", price: 126.0, previous_close: 120.0), live_quote("TJX", price: 102.0, previous_close: 95.0))
    refresh

    stream = html.css("turbo-stream").sole
    expect(stream.to_h).to include("action" => "update", "method" => "morph", "target" => "live_yearly_runs")
    expect(rows(Nokogiri::HTML5.fragment(stream.at_css("template").inner_html)).last).to eq(["$102.00", "+2.0%"])
    expect(response.headers["X-Next-Update"].to_i).to be_positive
  end

  it "keeps the tables on screen while prices are missing" do
    publish(live_quote("CTAS", price: 126.0, previous_close: 120.0))
    refresh

    expect(html.css("turbo-stream")).to be_empty
  end

  it "dates the close of a stock that has no current price" do
    publish(live_quote("CTAS", price: 126.0, previous_close: 120.0), asked: %w[CTAS TJX])
    refresh

    stream = html.css("turbo-stream").sole
    expect(rows(Nokogiri::HTML5.fragment(stream.at_css("template").inner_html)))
      .to eq([["$126.00 Live", "+26.0%"], ["$95.00 Close Dec 22", "−5.0%"]])
  end

  it "gives the day of the session just over in its header, before its closes are stored", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 23)
    publish(closing_quote("CTAS", price: 126.0, previous_close: 120.0), closing_quote("TJX", price: 102.0, previous_close: 95.0))
    get "/stocks-up-every-year"

    expect(price_headers("#us")).to eq(["Price Close Dec 23"])
    expect(rows).to eq([["$126.00", "+26.0%"], ["$102.00", "+2.0%"]])
  end

  it "gives the closes of each market their own day", :aggregate_failures do
    seed("OR.PA", 120, on: Date.new(2026, 12, 23), currency: "EUR")
    publish(asked: %w[CTAS TJX OR.PA])
    get "/stocks-up-every-year"

    expect([price_headers("#us"), price_headers("#cac40")]).to eq([["Price Close Dec 22"], ["Price Close Dec 23"]])
    expect(rows.map(&:first)).to eq(["$120.00", "$95.00"])
  end

  it "gives a stock of Paris its newer close while another is late, and New York ahead of both" do
    Asset.find_each do |stock|
      seed_asset_values(stock, [Date.new(2026, 12, 23)]) { { close: 120 } }
      stock.refresh_price_cache!
    end
    travel_to Time.utc(2026, 12, 24, 8)
    seed("OR.PA", 110, on: Date.new(2026, 12, 22), currency: "EUR")
    seed("CS.PA", 121, on: Date.new(2026, 12, 23), currency: "EUR")
    seed_asset_values(Asset.find_by!(symbol: "CS.PA"), [Date.new(2026, 12, 22)]) { { close: 110 } }
    publish(asked: %w[CTAS TJX OR.PA CS.PA])
    get "/stocks-up-every-year"

    expect(html.css("#cac40 tbody tr").map { |row| row.css("td").last.text.squish }).to eq(["+21.0%", "+10.0%"])
  end

  it "gives the close of Paris its own day while New York trades", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 18)
    seed("OR.PA", 120, on: Date.new(2026, 12, 23), currency: "EUR")
    publish(live_quote("CTAS", price: 126.0, previous_close: 120.0), live_quote("TJX", price: 102.0, previous_close: 95.0),
            live_quote("OR.PA", price: 120.0, zone: "Europe/Paris", at: Time.utc(2026, 12, 23, 16, 35),
                                opens_at: Time.utc(2026, 12, 23, 8), closes_at: Time.utc(2026, 12, 23, 16, 30)))
    get "/stocks-up-every-year"

    expect([price_headers("#us"), price_headers("#cac40")]).to eq([["Price Live"], ["Price Close Dec 23"]])
    expect(html.css("#cac40 tbody td:first-of-type").map { it.text.squish }).to eq(["€120.00"])
  end

  it "asks for the prices as a browser opens the page" do
    expect { get "/stocks-up-every-year", headers: { "Sec-Fetch-Dest" => "document" } }.to have_enqueued_job
  end

  it "leaves the year to New York once Paris has finished it", :aggregate_failures do
    seed("CS.PA", 130, on: Date.new(2026, 12, 31), currency: "EUR")
    travel_to Time.utc(2026, 12, 31, 18)
    get "/stocks-up-every-year"

    expect(html.css("#us thead th").last.text).to eq("2026")
    expect(html.css("#cac40 thead th").last.text).to eq("Weakest")
  end

  it "waits for the first close of every stock of Paris to begin a year", :aggregate_failures do
    travel_to Time.utc(2027, 1, 4, 20)
    seed("CS.PA", 130, on: Date.new(2026, 12, 31), currency: "EUR")
    seed("OR.PA", 143, on: Date.new(2027, 1, 4), currency: "EUR")
    seed_asset_values(Asset.find_by!(symbol: "OR.PA"), [Date.new(2026, 12, 31)]) { { close: 130 } }
    get "/stocks-up-every-year"

    expect(html.css("#cac40 thead th").last.text).to eq("Weakest")
    expect(price_headers("#cac40")).to eq(["Price Close Dec 31"])
    expect(html.css("#cac40 tbody td:first-of-type").map { it.text.squish }).to eq(["€130.00", "€130.00"])
  end

  it "follows New York into a year that a stock of Paris is late for", :aggregate_failures do
    travel_to Time.utc(2027, 1, 5, 16)
    %w[CTAS TJX].each do |symbol|
      stock = Asset.find_by!(symbol: symbol)
      seed_asset_values(stock, [Date.new(2026, 12, 31), Date.new(2027, 1, 4)]) { |_date, i| { close: 120 + (6 * i) } }
      stock.refresh_price_cache!
    end
    seed("OR.PA", 130, on: Date.new(2026, 12, 31), currency: "EUR")
    seed("CS.PA", 143, on: Date.new(2027, 1, 4), currency: "EUR")
    seed_asset_values(Asset.find_by!(symbol: "CS.PA"), [Date.new(2026, 12, 31)]) { { close: 130 } }
    publish(live_quote("CTAS", price: 132.0, previous_close: 126.0), live_quote("TJX", price: 138.0, previous_close: 126.0),
            live_quote("OR.PA", price: 150.0, previous_close: 130.0, zone: "Europe/Paris"))
    get "/stocks-up-every-year"

    expect(price_headers("#us")).to eq(["Price Live"])
    expect(rows).to eq([["$132.00", "+10.0%"], ["$138.00", "+15.0%"]])
    expect(price_headers("#cac40")).to eq(["Price Close Dec 31"])
    expect(html.css("#cac40 tbody td:first-of-type").map { it.text.squish }).to eq(["€130.00", "€130.00"])
    expect(%w[#us #cac40].map { html.at_css(it).text.include?("At the close of") }).to eq([false, true])
  end

  it "has no column for a year without a close", :aggregate_failures do
    travel_to Time.utc(2027, 1, 2, 16)
    Asset.find_each { |stock| seed_asset_values(stock, [Date.new(2026, 12, 31)]) { { close: 130 } } && stock.refresh_price_cache! }
    get "/stocks-up-every-year"

    expect(html.css("#us thead th").last.text).to eq("Weakest")
    expect(html.at_css("#us").text.squish).to include("rose in each of the last 7, up to 2026")
    refresh
    expect(response).to have_http_status(:no_content)
  end
end
