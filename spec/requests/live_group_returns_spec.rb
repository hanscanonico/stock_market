# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The returns of a group at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before do
    travel_to Time.utc(2026, 12, 23, 15)
    seed("OR.PA", "L'Oréal S.A.", { Date.new(2021, 12, 16) => 80, Date.new(2025, 12, 23) => 90, Date.new(2025, 12, 31) => 100 })
    seed("RNO.PA", "Renault S.A.", { Date.new(2025, 12, 31) => 160 })
  end

  def seed(symbol, name, closes, type: :stock, currency: "EUR")
    asset = create(type, symbol: symbol, name: name, currency: currency)
    closes = closes.merge(Date.new(2026, 12, 22) => 120)
    seed_asset_values(asset, closes.keys) { |date, _i| { close: closes.fetch(date) } }
    asset.refresh_price_cache!
  end

  def paris(symbol, **attributes)
    live_quote(symbol, zone: "Europe/Paris", previous_close: 120.0, opens_at: Time.utc(2026, 12, 23, 8), closes_at: Time.utc(2026, 12, 23, 16, 30), **attributes)
  end

  def html = response.parsed_body
  def cells(rows) = rows.map { |row| row.css(".instrument-name span:first-child, td").map { it.text.squish } }
  def table = cells(html.css(".group-returns tbody tr"))

  def refresh(path = "/live-markets/cac-40-stocks")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  def refreshed = html.css("turbo-stream").to_h { |stream| [stream["target"], stream.at_css("template").inner_html] }
  def refreshed_state = Nokogiri::HTML5.fragment(refreshed.fetch("listed_state")).text.squish
  def refreshed_row(id) = cells(Nokogiri::HTML5.fragment("<table>#{refreshed.fetch(id)}</table>").css("tr")).sole

  it "carries each return on to the current price, in the order of the last close", :aggregate_failures do
    publish(paris("OR.PA", price: 60.0), paris("RNO.PA", price: 180.0))
    get "/cac-40-stocks"

    expect(price_headers).to eq(["Price Live"])
    expect(table).to eq([["L'Oréal S.A.", "€60.00 −50.00%", "−40.0%", "−33.3%", "−25%", "—"],
                         ["Renault S.A.", "€180.00 +50.00%", "+12.5%", "—", "—", "—"]])
    expect(html.at_css("main").text.squish).to include(
      "Prices follow the markets while they are open. The order is that of the close of Dec 22, 2026.",
      "Since the start of 2026, 1 of 2 stocks has risen. Median return: −13.8%."
    )
  end

  it "gives a stock without a current price its last close, with the date", :aggregate_failures do
    publish(paris("RNO.PA", price: 180.0))
    get "/cac-40-stocks"

    expect(table.first).to eq(["L'Oréal S.A.", "€120.00 +20.00% Close Dec 22", "+20.0%", "+33.3%", "+50%", "—"])
  end

  it "refreshes the rows and their summary", :aggregate_failures do
    publish(paris("OR.PA", price: 126.0), paris("RNO.PA", price: 180.0))
    refresh

    expect(refreshed.keys).to eq(%w[group_summary or_pa_row rno_pa_row])
    expect(refreshed["group_summary"].squish).to eq("Since the start of 2026, 2 of 2 stocks have risen. Median return: +19.3%.")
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
    expect(html.at_css("#live_group_returns")["data-live-quotes-url-value"]).to eq("/fr/live-markets/cac-40-stocks?period=five_years")

    publish(paris("OR.PA", price: 126.0), paris("RNO.PA", price: 180.0))
    refresh("/fr/live-markets/cac-40-stocks?period=five_years")
    expect(refreshed["group_summary"]).to match(/En cinq ans, l'unique action a monté|En cinq ans, 1 action sur 1 a monté/)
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

    expect(table.first.first(3)).to eq(["L'Oréal S.A.", "€126.00 +5.00% Close Dec 23", "+26.0%"])
    expect(html.at_css("main").text).to include("The order is that of the close of Dec 22, 2026.")
  end

  it "keeps the newest close of a stock whose session the others don't have yet", :aggregate_failures do
    travel_to Time.utc(2026, 12, 24, 3, 46)
    stock = Asset.find_by!(symbol: "OR.PA")
    seed_asset_values(stock, [Date.new(2026, 12, 23)]) { { close: 126 } }
    stock.refresh_price_cache!
    publish(paris("OR.PA", price: 126.0, at: Time.utc(2026, 12, 23, 16, 35)), paris("RNO.PA", price: 114.0, at: Time.utc(2026, 12, 23, 16, 35)))
    get "/cac-40-stocks"

    expect(price_headers).to eq(["Price Close Dec 23"])
    expect(table.map { |row| row.first(3) }).to eq([["L'Oréal S.A.", "€126.00 +5.00%", "+26.0%"], ["Renault S.A.", "€114.00 −5.00%", "−28.8%"]])
  end

  it "waits for the closes to follow a split before it counts the day", :aggregate_failures do
    publish(paris("OR.PA", price: 61.0, previous_close: 60.0))
    get "/cac-40-stocks"

    expect(price_headers).to eq(["Price Close Dec 22"])
    expect(table.first.first(3)).to eq(["L'Oréal S.A.", "€120.00 +20.00%", "+20.0%"])
  end

  it "gives the day of an open page in its rows, until they share it again", :aggregate_failures do
    get "/cac-40-stocks"
    expect(price_headers).to eq(["Price Close Dec 22"])
    address = followed_address("live_group_returns")
    travel_to Time.utc(2026, 12, 23, 22)

    publish(paris("OR.PA", price: 126.0, at: Time.utc(2026, 12, 23, 16, 35)), asked: %w[OR.PA RNO.PA])
    refresh(address)
    expect([refreshed_state, *%w[or_pa_row rno_pa_row].map { refreshed_row(it).second }]).to eq(["", "€126.00 +5.00% Close Dec 23", "€120.00 −25.00% Close Dec 22"])

    publish(paris("RNO.PA", price: 114.0, at: Time.utc(2026, 12, 23, 16, 35)))
    refresh(address)
    expect([refreshed_state, *%w[or_pa_row rno_pa_row].map { refreshed_row(it).second }]).to eq(["Close Dec 23", "€126.00 +5.00%", "€114.00 −5.00%"])
  end

  it "redraws the header of a group longer than the prices that an answer asks for" do
    stub_const("LiveQuotes::PriceList::MOST", 1)
    get "/cac-40-stocks"
    publish(paris("OR.PA", price: 126.0))
    refresh(followed_address("live_group_returns"))

    expect([refreshed_state, *%w[or_pa_row rno_pa_row].map { refreshed_row(it).second }]).to eq(["", "€126.00 +5.00% Live", "€120.00 −25.00% Close Dec 22"])
  end

  it "keeps the change of a later close out of a row that is at the one before" do
    stock = Asset.find_by!(symbol: "OR.PA")
    now = GroupReturns::PricesNow.new(rows: [instance_double(Assets::GroupReturnsService::Row, symbol: "OR.PA")], session_date: Date.new(2026, 12, 23))
    expect(stock.current_price_date).to eq(Date.new(2026, 12, 22))
    expect(now.day_change("OR.PA")).to be_nil
  end

  describe "the stocks of an industry" do
    before do
      { "NVDA" => [:stock, 100], "MU" => [:stock, 80], "JPM" => [:stock, 60], "^SP500TR" => [:index, 100] }.each do |symbol, (type, start)|
        seed(symbol, symbol, { Date.new(2025, 12, 31) => start }, type: type, currency: "USD")
      end
    end

    def new_york(symbol, price) = live_quote(symbol, price: price, previous_close: 120.0)

    it "carries them and the index to the current prices, and refreshes them", :aggregate_failures do
      publish(new_york("NVDA", 132.0), new_york("MU", 108.0), new_york("^SP500TR", 126.0))
      get "/stocks/semiconductors"

      expect(table).to eq([["MU", "$108.00 −10.00%", "+35.0%", "—", "—", "—"], ["NVDA", "$132.00 +10.00%", "+32.0%", "—", "—", "—"]])
      expect(html.at_css("#group_summary").text.squish)
        .to eq("Since the start of 2026, 2 of these 2 stocks have beaten the S&P 500, which has returned +26.0%. Their median return is +33.5%.")
      expect(html.at_css("#live_group_returns")["data-live-quotes-url-value"]).to eq("/live-markets/semiconductors?period=year_to_date")
      expect(html.at_css("main").text).to include(I18n.t("group_returns.ex_dividend"))

      travel 1.second
      publish(new_york("NVDA", 126.0))
      refresh("/fr/live-markets/semiconductors")
      expect(refreshed.keys).to eq(%w[group_summary mu_row nvda_row])
      expect(refreshed["group_summary"].squish).to match(/\ADepuis le début de 2026, 1 de ces 2 actions a battu le S&amp;P 500/)
      expect(refreshed_row("nvda_row").second).to match(/\A126,00.\$ \+5,00.% En direct\z/)
    end

    it "refreshes the period on screen" do
      { "NVDA" => 60, "MU" => 100, "^SP500TR" => 80 }.each do |symbol, close|
        seed_asset_values(Asset.find_by!(symbol: symbol), [Date.new(2021, 12, 16)]) { { close: close } }
      end
      publish(new_york("NVDA", 132.0), new_york("MU", 108.0), new_york("^SP500TR", 126.0))
      refresh("/live-markets/semiconductors?period=five_years")

      expect(refreshed["group_summary"].squish)
        .to start_with("Over the past five years, 1 of these 2 stocks has beaten the S&amp;P 500, which has returned +58%.")
    end

    it "asks for the stocks of the group and the index as a browser opens the page" do
      get "/stocks/semiconductors", headers: { "Sec-Fetch-Dest" => "document" }

      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(contain_exactly("NVDA", "MU", "^SP500TR"), day: false).once
    end

    it "knows no other group", :aggregate_failures do
      refresh("/live-markets/tulips")
      expect(response).to have_http_status(:not_found)
      get "/stocks/tulips"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the ETFs of a type" do
    it "carries them on, with their symbols beside their names", :aggregate_failures do
      { "SCHD" => [:etf, 80], "VYM" => [:etf, 100], "^SP500TR" => [:index, 100] }.each do |symbol, (type, start)|
        seed(symbol, "Fund #{symbol}", { Date.new(2025, 12, 31) => start }, type: type, currency: "USD")
      end
      publish(*%w[SCHD VYM ^SP500TR].map { |symbol| live_quote(symbol, price: 132.0, previous_close: 120.0) })
      get "/etfs/dividend", headers: { "Sec-Fetch-Dest" => "document" }

      expect(html.at_css("#live_group_returns")["data-live-quotes-url-value"]).to eq("/live-markets/dividend?period=year_to_date")
      refresh("/fr/live-markets/dividend")
      expect(refreshed.keys).to eq(%w[group_summary schd_row vym_row])
      expect(refreshed["group_summary"].squish).to match(/\ADepuis le début de 2026, 1 de ces 2 fonds a battu le S&amp;P 500/)
      expect(refreshed_row("schd_row").first).to eq("SCHD")
    end
  end

  describe "the S&P 500 sectors" do
    # Up 20% and 50% this year at the last close, beside an index up 20%.
    before do
      { "XLK" => [:etf, 100], "XLE" => [:etf, 80], "^SP500TR" => [:index, 100] }.each do |symbol, (type, start)|
        seed(symbol, symbol, { Date.new(2025, 12, 31) => start }, type: type, currency: "USD")
      end
    end

    def new_york(symbol, price) = live_quote(symbol, price: price, previous_close: 120.0)

    it "carries the funds and the index they are compared with", :aggregate_failures do
      publish(new_york("XLK", 132.0), new_york("XLE", 108.0), new_york("^SP500TR", 126.0))
      get "/sp-500-sectors"

      expect(table).to eq([["Energy", "$108.00 −10.00%", "+35.0%", "—", "—", "—"], ["Technology", "$132.00 +10.00%", "+32.0%", "—", "—", "—"]])
      expect(html.at_css("main").text.squish).to include(
        "The order is that of the close of Dec 22, 2026.",
        "Since the start of 2026, 2 of 2 sectors have beaten the S&P 500, which has returned +26.0%."
      )
    end

    it "asks for the index too, and keeps the sentence until it is in", :aggregate_failures do
      publish(new_york("XLK", 132.0), new_york("XLE", 108.0))
      get "/fr/sp-500-sectors?period=year", headers: { "Sec-Fetch-Dest" => "document" }
      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["^SP500TR"], day: false).once
      expect(html.at_css("#live_group_returns")["data-live-quotes-url-value"]).to eq("/fr/live-markets/sp-500-sectors?period=year")

      refresh("/live-markets/sp-500-sectors")
      expect(refreshed.keys).to eq(%w[xle_row xlk_row])
      publish(new_york("^SP500TR", 144.0))
      refresh("/live-markets/sp-500-sectors")
      expect(refreshed["group_summary"].squish)
        .to eq("Since the start of 2026, none of the 2 sectors has beaten the S&amp;P 500, which has returned +44.0%.")
    end
  end

  context "with the sectors and their index at the prices of two days" do
    before do
      { "XLK" => 100, "XLE" => 80, "^SP500TR" => 96 }.each do |symbol, start|
        seed(symbol, symbol, { Date.new(2025, 12, 31) => start }, type: symbol.start_with?("^") ? :index : :etf, currency: "USD")
      end
      publish(live_quote("XLK", price: 132.0, previous_close: 120.0), live_quote("XLE", price: 108.0, previous_close: 120.0),
              asked: %w[XLK XLE ^SP500TR])
    end

    let(:at_the_close) do
      "Since the start of 2026, 1 of 2 sectors has beaten the S&P 500, which has returned +25.0%. " \
        "These figures are those of the close of Dec 22, 2026."
    end

    it "compares them at the last closes, and says so", :aggregate_failures do
      get "/sp-500-sectors"
      expect(table.map(&:third)).to eq(%w[+35.0% +32.0%])
      expect(html.at_css("#group_summary").text.squish).to eq(at_the_close)

      refresh("/live-markets/sp-500-sectors")
      expect(refreshed.keys).to eq(%w[xle_row xlk_row])
    end

    it "refreshes the rows without a return of the index for the period", :aggregate_failures do
      Asset.find_by!(symbol: "^SP500TR").asset_values.where(date: ..Date.new(2025, 12, 31)).delete_all
      publish(live_quote("^SP500TR", price: 132.0, previous_close: 120.0))
      get "/sp-500-sectors"
      expect(html.at_css("#group_summary")).to be_nil

      refresh("/live-markets/sp-500-sectors")
      expect(response).to have_http_status(:ok)
      expect(refreshed.keys).to eq(%w[xle_row xlk_row])
    end
  end

  context "with the largest ETFs" do
    before do
      stub_const("LiveQuotes::PriceList::MOST", 2)
      { "VOO" => 100, "GLD" => 80, "TLT" => 125, "^SP500TR" => 96 }.each do |symbol, start|
        seed(symbol, symbol, { Date.new(2025, 12, 31) => start }, type: symbol.start_with?("^") ? :index : :etf, currency: "USD")
      end
      publish(live_quote("GLD", price: 132.0, previous_close: 120.0), live_quote("VOO", price: 126.0, previous_close: 120.0),
              live_quote("TLT", price: 60.0, previous_close: 120.0))
    end

    it "follows the first funds, and compares them all at the last closes", :aggregate_failures do
      get "/largest-etfs"

      expect(price_headers).to eq(["Price Live"])
      expect(table).to eq([["GLD", "$132.00 +10.00%", "+65.0%", "—", "—", "—"],
                           ["VOO", "$126.00 +5.00%", "+26.0%", "—", "—", "—"],
                           ["TLT", "$120.00 −4.00% Close Dec 22", "−4.0%", "—", "—", "—"]])
      expect(html.at_css("#group_summary").text.squish).to start_with("Since the start of 2026, 1 of 3 funds has beaten the S&P 500, whose return is +25.0%.")
        .and end_with("These figures are those of the close of Dec 22, 2026.")
      expect(html.at_css("main").text).to include(I18n.t("group_returns.ex_dividend"))
    end

    it "asks for the prices of the first funds only" do
      travel 2.minutes
      get "/largest-etfs?period=year_to_date", headers: { "Sec-Fetch-Dest" => "document" }

      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(%w[GLD VOO], day: false).once
    end

    it "refreshes the funds it follows, and takes the others back to their close", :aggregate_failures do
      refresh("/live-markets/largest-etfs?period=year_to_date")

      expect(refreshed.keys).to eq(%w[group_summary gld_row voo_row tlt_row])
      expect(refreshed_row("voo_row")).to eq(["VOO", "$126.00 +5.00% Live", "+26.0%", "—", "—", "—"])
      expect(refreshed["group_summary"]).to include("1 of 3 funds").and include("close of Dec 22, 2026")
    end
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
