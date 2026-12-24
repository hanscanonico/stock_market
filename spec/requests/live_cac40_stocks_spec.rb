# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The CAC 40 stocks at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 15)
    seed("OR.PA", "L'Oréal S.A.", Date.new(2021, 12, 16) => 80, Date.new(2025, 12, 23) => 90, Date.new(2025, 12, 31) => 100)
    seed("RNO.PA", "Renault S.A.", Date.new(2025, 12, 31) => 160)
  end

  def seed(symbol, name, closes)
    stock = create(:stock, symbol: symbol, name: name, currency: "EUR")
    closes = closes.merge(Date.new(2026, 12, 22) => 120)
    seed_asset_values(stock, closes.keys) { |date, _i| { close: closes.fetch(date) } }
    stock.refresh_price_cache!
  end

  def paris(symbol, **attributes)
    live_quote(symbol, zone: "Europe/Paris", previous_close: 120.0, opens_at: Time.utc(2026, 12, 23, 8), closes_at: Time.utc(2026, 12, 23, 16, 30), **attributes)
  end

  def html = response.parsed_body
  def cells(rows) = rows.map { |row| row.css("td").map { it.text.squish } }
  def table = cells(html.css(".group-returns tbody tr"))

  def refresh(path = "/live-markets/cac-40-stocks")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  def refreshed = html.css("turbo-stream").to_h { |stream| [stream["target"], stream.at_css("template").inner_html] }
  def refreshed_row(id) = cells(Nokogiri::HTML5.fragment("<table>#{refreshed.fetch(id)}</table>").css("tr")).sole

  it "carries each return on to the current price, in the order of the last close", :aggregate_failures do
    publish(paris("OR.PA", price: 60.0), paris("RNO.PA", price: 180.0))
    get "/cac-40-stocks"

    expect(table).to eq([["L'Oréal S.A.", "€60.00 −50.00% Live", "−40.0%", "−33.3%", "−25%", "—"],
                         ["Renault S.A.", "€180.00 +50.00% Live", "+12.5%", "—", "—", "—"]])
    expect(html.at_css("main").text.squish).to include(
      "Prices follow the markets while they are open. The others are daily closes, with their date. The stocks stay in the order of the close of Dec 22, 2026.",
      "Since the start of 2026, 1 of 2 stocks has risen. Median return: −13.8%."
    )
  end

  it "gives a stock without a current price its last close, with the date", :aggregate_failures do
    publish(paris("RNO.PA", price: 180.0))
    get "/cac-40-stocks"

    expect(table.first).to eq(["L'Oréal S.A.", "€120.00 Close Dec 22, 2026", "+20.0%", "+33.3%", "+50%", "—"])
  end

  it "refreshes the rows and their summary", :aggregate_failures do
    publish(paris("OR.PA", price: 126.0), paris("RNO.PA", price: 180.0))
    refresh

    expect(refreshed.keys).to eq(%w[cac40_summary or_pa_row rno_pa_row])
    expect(refreshed["cac40_summary"].squish).to eq("Since the start of 2026, 2 of 2 stocks have risen. Median return: +19.3%.")
    expect(refreshed_row("or_pa_row")).to eq(["L'Oréal S.A.", "€126.00 +5.00% Live", "+26.0%", "+40.0%", "+58%", "—"])
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
    expect(RefreshLiveQuotesJob).not_to have_been_enqueued
  end

  it "asks for the prices that lack, and keeps the figures shown until they come", :aggregate_failures do
    publish(paris("OR.PA"))
    refresh

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["RNO.PA"], day: false).once
    expect(refreshed.keys).to eq(%w[or_pa_row])
  end

  it "asks as a browser opens the page, and refreshes the period on screen", :aggregate_failures do
    get "/fr/cac-40-stocks?period=five_years", headers: { "Sec-Fetch-Dest" => "document" }

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(contain_exactly("OR.PA", "RNO.PA"), day: false).once
    expect(html.at_css("#live_cac40")["data-live-quotes-url-value"]).to eq("/fr/live-markets/cac-40-stocks?period=five_years")

    publish(paris("OR.PA", price: 126.0), paris("RNO.PA", price: 180.0))
    refresh("/fr/live-markets/cac-40-stocks?period=five_years")
    expect(refreshed["cac40_summary"]).to match(/En cinq ans, l'unique action a monté|En cinq ans, 1 action sur 1 a monté/)
  end

  it "keeps the returns of a finished year through the first session of the next", :aggregate_failures do
    Assets::Value.where(date: Date.new(2026, 12, 22)).update_all(date: Date.new(2026, 12, 31))
    Asset.find_each(&:refresh_price_cache!)
    travel_to Time.utc(2027, 1, 4, 15)
    publish(paris("OR.PA", price: 60.0, opens_at: Time.utc(2027, 1, 4, 8), closes_at: Time.utc(2027, 1, 4, 16, 30)))
    get "/cac-40-stocks"

    expect(html.at_css("h1").text).to eq("CAC 40 stocks in 2026, and over 1, 5 and 10 years")
    expect(html.at_css("main").text.squish).to include("At the close of Dec 31, 2026.")
    expect(table.first.first(3)).to eq(["L'Oréal S.A.", "€120.00", "+20.0%"])
    refresh
    expect(response).to have_http_status(:no_content)
  end

  it "gives the last price of the session with its date, until the closes are in", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 22)
    publish(paris("OR.PA", price: 126.0, at: Time.utc(2026, 12, 23, 16, 35)))
    get "/cac-40-stocks"

    expect(table.first.first(3)).to eq(["L'Oréal S.A.", "€126.00 +5.00% Close Dec 23, 2026", "+26.0%"])
    expect(html.at_css("main").text).to include("in the order of the close of Dec 22, 2026.")
  end

  it "keeps the newest close of a stock whose session the others don't have yet", :aggregate_failures do
    travel_to Time.utc(2026, 12, 24, 3, 46)
    stock = Asset.find_by!(symbol: "OR.PA")
    seed_asset_values(stock, [Date.new(2026, 12, 23)]) { { close: 126 } }
    stock.refresh_price_cache!
    publish(paris("OR.PA", price: 126.0, at: Time.utc(2026, 12, 23, 16, 35)), paris("RNO.PA", price: 114.0, at: Time.utc(2026, 12, 23, 16, 35)))
    get "/cac-40-stocks"

    expect(table.map { |row| row.first(3) }).to eq([["L'Oréal S.A.", "€126.00 +5.00% Close Dec 23, 2026", "+26.0%"],
                                                    ["Renault S.A.", "€114.00 −5.00% Close Dec 23, 2026", "−28.8%"]])
  end

  it "waits for the closes to follow a split before it counts the day" do
    publish(paris("OR.PA", price: 61.0, previous_close: 60.0))
    get "/cac-40-stocks"

    expect(table.first.first(3)).to eq(["L'Oréal S.A.", "€120.00 Close Dec 22, 2026", "+20.0%"])
  end

  context "with the current prices switched off" do
    before { Flipper.disable(:live_quotes) }

    it "stays on the closes and refreshes nothing", :aggregate_failures do
      get "/cac-40-stocks"
      expect(html.at_css("main").text.squish).to include("At the close of Dec 22, 2026. Prices may be delayed.")
      expect(html.at_css("[data-controller~=live-quotes]")).to be_nil
      expect(table.first.second).to eq("€120.00")

      refresh
      expect(response).to have_http_status(:not_found)
    end
  end
end
