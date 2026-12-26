# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Markets today" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:symbols) { %w[^GSPC XLE XLK XLU ^FTSE ^TNX GC=F EURUSD=X BTC-USD] }

  before do
    travel_to Time.utc(2026, 12, 23, 20, 15)
    { index: %w[^GSPC ^FTSE], etf: %w[XLK XLU XLE], interest_rate: %w[^TNX], commodity: %w[GC=F],
      foreign_exchange: %w[EURUSD=X], crypto: %w[BTC-USD] }.each do |type, all|
      all.each { |symbol| create(type, symbol: symbol, currency: "USD", current_price: 100, daily_change_percent: 1.5, current_price_date: Date.new(2026, 12, 22)) }
    end
  end

  def html = response.parsed_body
  def rows(group) = cells(html.css("##{group} tbody tr"))
  def cells(rows) = rows.map { |row| row.css("th, td").map { it.text.squish } }

  def refresh(path = "/live-current-markets") = get(path, headers: { "Accept" => "text/vnd.turbo-stream.html" })

  def refreshed_groups
    refresh
    html.css("turbo-stream").pluck("target") - %w[exchange_hours]
  end

  def refreshed(group, *path)
    refresh(*path)
    cells(Nokogiri::HTML5.fragment("<table>#{html.at_css("turbo-stream[target=#{group}_rows] template").inner_html}</table>").css("tr"))
  end

  it "gives each market its current price, or its last close with its date above", :aggregate_failures do
    publish(live_quote("^GSPC", price: 102.5), live_quote("GC=F", price: 97.0, at: 10.minutes.ago),
            live_quote("^TNX", price: 5.02, previous_close: 5.01))
    get "/markets-today"

    expect(html.css("main h2").map(&:text)).to eq(["US indexes", "S&P 500 sectors", "Indexes outside the US", "Treasury yields", "Commodities", "The dollar", "Crypto"])
    expect(rows("us_indexes")).to eq([["S&P 500 ^GSPC", "102.50 Live", "▲ +2.50%"]])
    expect(price_headers("#us_indexes")).to eq(["Price"])
    expect(price_headers("#world")).to eq(["Price Close Dec 22"])
    expect(rows("world")).to eq([["FTSE 100, London ^FTSE", "100.00", "▲ +1.50%"]])
    expect(rows("commodities")).to eq([["Gold GC=F", "$97.00 Delayed", "▼ -3.00%"]])
    expect(rows("yields")).to eq([["10 years ^TNX", "5.02% Live", "▲ +0.01 pt"]])
    expect(html.text).to include("Prices follow the markets while they are open.")
  end

  it "dates the rows of an open page that don't close on the day above their group", :aggregate_failures do
    get "/markets-today"
    address = html.at_css("#live_list")["data-live-quotes-url-value"]
    publish(live_quote("^FTSE", price: 101.0, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago), asked: symbols)

    expect(refreshed("sectors", address).map(&:second)).to eq(["$100.00"] * 3)
    expect(refreshed("world", address).map(&:second)).to eq(["101.00 Close Dec 23"])
  end

  it "gives no direction to a change too small to be written, nor to its line", :aggregate_failures do
    drawn = [[60, 4.996], [40, 5.004], [20, 4.998]].map { |ago, rate| [ago.minutes.ago.to_i, rate] }
    publish(live_quote("^TNX", price: 4.997, previous_close: 5.0, points: drawn))
    get "/markets-today"

    expect(rows("yields")).to eq([["10 years ^TNX", "5.00% Live", "0.00 pt"]])
    expect(html.at_css("#yields .asset-table-change .unchanged")).to be_present
    expect(html.at_css("#yields .day-chart-line")["class"]).to eq("day-chart-line is-unchanged")
  end

  describe "the hours of the exchanges" do
    def hours = html.at_css("#exchange_hours").text.squish

    def hours_at(time, path = "/markets-today")
      travel_to ActiveSupport::TimeZone["America/New_York"].parse(time)
      get path
      hours
    end

    it "says after a close which day it opens again, past a holiday", :aggregate_failures do
      expect(hours_at("2026-12-24 13:30")).to eq("New York is closed on Friday, December 25, for Christmas. The next regular session opens on Monday, December 28 at 9:30 AM.")
      expect(hours_at("2026-12-28 16:30")).to eq("The next regular session in New York opens on Tuesday, December 29 at 9:30 AM.")
    end

    it "gives French readers the hours of Paris, then those of New York in their time", :aggregate_failures do
      expect(hours_at("2026-12-24 13:30", "/fr/markets-today"))
        .to eq("La Bourse de Paris est fermée le vendredi 25 décembre pour Noël. La prochaine séance normale ouvre le lundi 28 décembre à 09:00. " \
               "La Bourse de New York est fermée le vendredi 25 décembre pour Noël. La prochaine séance normale ouvre le lundi 28 décembre à 15:30, heure de Paris.")
      expect(hours_at("2027-03-15 08:00", "/fr/markets-today")).to eq("La prochaine séance normale à New York ouvre le lundi 15 mars à 14:30, heure de Paris.")
      expect(hours_at("2026-12-28 12:00", "/fr/markets-today")).to eq("La prochaine séance normale à Paris ouvre le mardi 29 décembre à 09:00.")
    end

    it "says before a short day that it ends early", :aggregate_failures do
      expect(hours_at("2027-11-25 18:00")).to eq("New York is closed on Thursday, November 25, for Thanksgiving. The next regular session opens on Friday, November 26 at 9:30 AM. It ends early, at 1:00 PM.")
      expect(hours_at("2027-11-26 08:00", "/fr/markets-today")).to eq("La prochaine séance normale à New York ouvre le vendredi 26 novembre à 15:30, heure de Paris. Elle se termine plus tôt, à 19:00.")
      expect(hours_at("2026-12-31 05:00", "/fr/markets-today")).to start_with("La Bourse de Paris ferme plus tôt aujourd'hui, à 14:05.")
    end

    it "says nothing during a usual session, and that a short day ends early", :aggregate_failures do
      expect(hours_at("2026-12-28 11:00")).to eq("")
      expect(hours_at("2027-11-26 11:00")).to eq("New York closes early today, at 1:00 PM.")
    end

    it "follows the clock with the prices" do
      travel_to Time.utc(2026, 12, 28, 21, 5)
      refresh
      expect(html.at_css("turbo-stream[target=exchange_hours] template").inner_html).to include("opens on Tuesday, December 29 at 9:30 AM")
    end

    it "names every holiday in both languages", :aggregate_failures do
      [NewYorkSession, ParisSession].flat_map { |exchange| exchange::HOLIDAYS.values }.uniq.product(%i[en fr]).each do |name, locale|
        expect(I18n.exists?("exchange_hours.holidays.#{name}", locale)).to be(true), "#{name} in #{locale}"
      end
    end
  end

  it "puts the best sector of the day first, and one without a change last" do
    Asset.find_by!(symbol: "XLK").update!(daily_change_percent: nil)
    Asset.find_by!(symbol: "XLU").update!(daily_change_percent: -0.8)
    publish(live_quote("XLE", price: 103.0))
    get "/markets-today"

    expect(rows("sectors").map(&:first)).to eq(["Energy XLE", "Utilities XLU", "Technology XLK"])
  end

  it "puts them in the day's order once the prices come, for a page opened without", :aggregate_failures do
    { "XLK" => 2.0, "XLU" => 0.5, "XLE" => -1.0 }.each { |symbol, change| Asset.find_by!(symbol: symbol).update!(daily_change_percent: change) }
    get "/markets-today"
    expect(rows("sectors").map(&:first)).to eq(["Technology XLK", "Utilities XLU", "Energy XLE"])

    publish(live_quote("XLK", price: 97.0), live_quote("XLU", price: 100.4), live_quote("XLE", price: 103.0))
    expect(refreshed("sectors")).to eq([["Energy XLE", "$103.00 Live", "▲ +3.00%"], ["Utilities XLU", "$100.40 Live", "▲ +0.40%"],
                                        ["Technology XLK", "$97.00 Live", "▼ -3.00%"]])
    expect(response.headers).to include("X-Next-Update" => "1", "X-Robots-Tag" => "noindex")
  end

  it "leaves the rows of a group as they are while one of its prices is on its way", :aggregate_failures do
    publish(live_quote("XLK", price: 97.0), live_quote("XLU", price: 100.4), live_quote("BTC-USD", price: 104.0))
    expect(refreshed_groups).to eq(%w[crypto_rows])
    expect(response.headers).to include("X-Next-Update" => "1")

    publish(live_quote("XLE", price: 103.0))
    expect(refreshed_groups).to include("sectors_rows")

    travel 1.hour
    expect(refreshed_groups).to be_empty

    LiveQuotes::Board.pause(15.minutes)
    expect(refreshed_groups).to include("sectors_rows", "crypto_rows")
  end

  it "keeps the usual order of the other groups, whatever the day" do
    create(:index, symbol: "^DJI", currency: "USD", current_price: 100, daily_change_percent: 9, current_price_date: Date.new(2026, 12, 22))
    get "/markets-today"

    expect(rows("us_indexes").map(&:first)).to eq(["S&P 500 ^GSPC", "Dow Jones ^DJI"])
  end

  it "follows all of them with one address, which updates parts of the page", :aggregate_failures do
    publish(live_quote("^GSPC", price: 102.5), live_quote("BTC-USD", price: 104.0))
    get "/markets-today"
    address = html.at_css("#live_list")["data-live-quotes-url-value"]
    ids = html.css("[id]").pluck("id")
    get address, headers: { "Accept" => "text/vnd.turbo-stream.html" }

    expect(html.css("turbo-stream").pluck("target")).to be_present.and all(be_in(ids))
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(match_array(symbols - %w[^GSPC BTC-USD]), day: true).once
  end

  it "reads no day from an address that someone changed", :aggregate_failures do
    publish(live_quote("^GSPC", price: 102.5), asked: symbols)

    %w[noted[]=x noted=x noted[world][]=x].each do |noted|
      expect(refreshed("world", "/live-current-markets?#{noted}").map(&:second)).to eq(["100.00 Close Dec 22"]), noted
    end
  end

  it "speaks French", :aggregate_failures do
    get "/fr/markets-today"

    expect(html.at_css("h1").text).to eq("Les marchés du jour")
    expect(price_headers("#world")).to eq(["Prix Clôture 22 déc."])
    expect(rows("world")).to eq([["FTSE 100, Londres ^FTSE", "100,00", "▲ +1,50 %"]])
  end

  it "shows daily closes with the switch off", :aggregate_failures do
    Flipper.disable(:live_quotes)
    get "/markets-today"

    expect(price_headers("#crypto")).to eq(["Price Close Dec 22"])
    expect(rows("crypto")).to eq([["Bitcoin BTC-USD", "$100.00", "▲ +1.50%"]])
    expect(html.at_css("#live_list")).to be_nil
    expect(html.text).to include("Prices are daily closes")
  end

  it "leaves out a market without a price, and its group", :aggregate_failures do
    Asset.where(symbol: "GC=F").update_all(current_price_date: nil)
    get "/markets-today"

    expect(html.at_css("#commodities")).to be_nil
    expect(html.at_css("#crypto")).to be_present
  end

  it "says so if it has no price at all" do
    Asset.update_all(current_price_date: nil)
    get "/markets-today"

    expect(html.at_css("main").text.squish).to include(I18n.t("movers.no_prices"))
  end

  it "is reached from the home page and the footer", :aggregate_failures do
    get "/fr"

    expect(html.at_css(".market-strip a[href='/fr/markets-today']").text).to eq("Tous les marchés du jour")
    expect(html.at_css("footer a[href='/fr/markets-today']").text).to eq("Marchés du jour")
  end

  describe "its markets" do
    let(:listed) { MainMarkets::SYMBOLS }

    it "all fit in one list and are followed by the site", :aggregate_failures do
      expect(listed.size).to be <= LiveQuotes::PriceList::MOST
      expect(Asset.all_defined_symbols.pluck(:symbol)).to include(*listed)
    end

    %i[en fr].each do |locale|
      it "all have a name in #{locale}" do
        names = I18n.t("markets.names", locale: locale).merge(I18n.t("current_markets.names", locale: locale))

        expect(names.values_at(*listed.map(&:to_sym))).to all(be_present)
      end
    end
  end
end
