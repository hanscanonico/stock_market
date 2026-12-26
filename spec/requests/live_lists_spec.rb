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
      [row.at_css(".instrument-name span").text, *row.css(".asset-table-price, .asset-table-change").map { it.text.squish }]
    end
  end

  def updates(path, **headers)
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html", **headers }
    response.parsed_body.css("turbo-stream").to_h do |stream|
      [stream["target"] || stream["targets"][/\A\[id\$=(.+)\]\z/, 1], stream.at_css("template").inner_html.gsub(/<[^>]+>/, " ").squish]
    end
  end

  def main_text = response.parsed_body.at_css("main").text.squish
  def next_answer = updates(followed_address)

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
                          ["NVDA", "$101.00 Close Dec 23", "▲ +1.00%"], ["TSLA", "$100.00 Close Dec 22", "▲ +1.50%"]])
      expect(price_headers).to eq(["Price"])
      expect(followed_symbols).to eq(%w[AAPL MSFT NVDA TSLA])
      expect(response.body).to include("Prices follow the markets while they are open.")
    end

    it "carries the return of the past year on to the price of the moment", :aggregate_failures do
      apple = Asset.find_by_symbol("AAPL")
      seed_asset_values(apple, [Date.new(2025, 12, 23), Date.new(2026, 12, 22)]) { |_date, i| { close: [50, 100][i] } }
      get "/instruments"
      expect(response.parsed_body.at_css("#live_year_asset_#{apple.id}").text.squish).to eq("+105.0%")
      expect(response.parsed_body.css(".asset-table-year .day-chart-line").size).to eq(1)

      publish(live_quote("AAPL", price: 101.0))
      expect(next_answer).to include("live_year_asset_#{apple.id}" => "+102.0%")
    end

    it "redraws the line of the past year with its return", :aggregate_failures do
      apple = Asset.find_by_symbol("AAPL")
      seed_asset_values(apple, [Date.new(2025, 12, 23), Date.new(2026, 12, 22)]) { |_date, i| { close: [101, 100][i] } }
      publish(live_quote("AAPL", price: 100.5))
      get "/instruments"
      opened = response.parsed_body.at_css(".day-chart-line")
      publish(live_quote("AAPL", price: 102.5))
      get followed_address
      refreshed = response.parsed_body.at_css(".day-chart-line")

      expect([opened, refreshed].pluck("class")).to eq(["day-chart-line is-negative", "day-chart-line is-positive"])
      expect([opened, refreshed].pluck("points")).to eq(["0,45 299,55 300,50", "0,53 299,62 300,38"])
    end

    it "keeps daily closes once ranked by their change", :aggregate_failures do
      get "/instruments?sort=rises"

      expect(price_headers).to eq(["Price Close Dec 22"])
      expect(rows.map(&:second)).to all(eq("$100.00"))
      expect(followed_symbols).to be_nil
      expect(response.body).to include("Prices are daily closes")
    end

    it "keeps daily closes with the feature switched off", :aggregate_failures do
      Flipper.disable(:live_quotes)
      get "/instruments"

      expect(price_headers).to eq(["Price Close Dec 22"])
      expect(rows.map(&:second)).to all(eq("$100.00"))
      expect(followed_symbols).to be_nil
      expect(response.body).to include("Prices are daily closes")
    end
  end

  describe "the state that most prices share" do
    it "is said once, above the prices", :aggregate_failures do
      publish(live_quote("AAPL", price: 102.5))
      get "/fr/instruments"

      expect(price_headers).to eq(["Prix Clôture 22 déc."])
      expect(rows.map(&:second)).to eq(["102,50 $ En direct", "100,00 $", "100,00 $", "100,00 $"])
    end

    it "is live during the session, and a price that isn't says its own", :aggregate_failures do
      publish(live_quote("AAPL"), live_quote("MSFT"), live_quote("NVDA"), live_quote("TSLA", at: 10.minutes.ago))
      get "/instruments"

      expect(price_headers).to eq(["Price Live"])
      expect(rows.map(&:second)).to eq(["$110.00", "$110.00", "$110.00", "$110.00 Delayed"])
    end

    it "comes without the time of a trade, which each price has" do
      publish(live_quote("AAPL", at: 1.minute.ago), live_quote("MSFT"), live_quote("NVDA"))
      get "/instruments"

      expect(response.parsed_body.at_css("thead .is-live").to_html).to eq('<span class="asset-table-price-date live-quote-status is-live">Live</span>')
    end

    it "is the day of the session just over, before its closes are stored", :aggregate_failures do
      travel_to Time.utc(2026, 12, 23, 23)
      publish(*%w[AAPL MSFT NVDA].map { |symbol| closing_quote(symbol, price: 101.0) })
      get "/instruments"

      expect(price_headers).to eq(["Price Close Dec 23"])
      expect(rows.map(&:second)).to eq(["$101.00", "$101.00", "$101.00", "$100.00 Close Dec 22"])
    end

    it "changes above an open page, with all its rows", :aggregate_failures do
      get "/instruments"
      publish(*%w[AAPL MSFT NVDA].map { |symbol| live_quote(symbol, price: 102.0) }, asked: %w[AAPL MSFT NVDA TSLA])
      expect(next_answer.values_at("listed_state", *ids_of_prices("AAPL", "TSLA"))).to eq(["Live", "$102.00", "$100.00 Close Dec 22"])

      travel_to Time.utc(2026, 12, 23, 23)
      publish(*%w[AAPL MSFT NVDA].map { |symbol| closing_quote(symbol, price: 101.0) }, asked: %w[AAPL MSFT NVDA TSLA])
      get "/instruments"
      expect(next_answer.values_at("listed_state", *ids_of_prices("AAPL", "TSLA"))).to eq(["Close Dec 23", "$101.00", "$100.00 Close Dec 22"])
    end

    it "stays above an open page while a price is on its way, and the rows that have another one say so", :aggregate_failures do
      get "/instruments"
      publish(*%w[AAPL MSFT NVDA].map { |symbol| live_quote(symbol, price: 102.0) })
      answer = next_answer

      expect(answer).not_to include("listed_state")
      expect(answer.values_at(*ids_of_prices("AAPL", "MSFT", "TSLA"))).to eq(["$102.00 Live", "$102.00 Live", nil])
    end

    it "is the same for live and delayed prices once the reader has paused them" do
      publish(live_quote("AAPL"), live_quote("MSFT"), *%w[NVDA TSLA].map { |symbol| live_quote(symbol, at: 10.minutes.ago) })
      get "/instruments"
      answer = updates(followed_address, "X-Prices-Paused" => "1")

      expect(answer.values_at("listed_state", *ids_of_prices("AAPL", "TSLA"))).to eq(["Paused", "$110.00", "$110.00"])
    end

    it "stays the day of the rows that no answer redraws", :aggregate_failures do
      stub_const("LiveQuotes::PriceList::MOST", 3)
      get "/instruments"
      publish(*%w[AAPL MSFT NVDA].map { |symbol| live_quote(symbol) })
      answer = next_answer

      expect(answer).not_to include("listed_state")
      expect(answer.values_at(*ids_of_prices("AAPL", "NVDA"))).to eq(["$110.00 Live"] * 2)
    end

    it "changes above rows that no answer redraws where they give their own day", :aggregate_failures do
      stub_const("LiveQuotes::PriceList::MOST", 3)
      publish(*%w[AAPL MSFT NVDA].map { |symbol| live_quote(symbol) })
      get "/instruments"
      expect([price_headers, rows.last.second]).to eq([["Price Live"], "$100.00 Close Dec 22"])

      travel_to Time.utc(2026, 12, 23, 23)
      publish(*%w[AAPL MSFT NVDA].map { |symbol| closing_quote(symbol, price: 101.0) })
      expect(next_answer.values_at("listed_state", *ids_of_prices("AAPL"))).to eq(["Close Dec 23", "$101.00"])
    end

    it "is unknown from an address that someone changed" do
      publish(live_quote("AAPL"))
      apple = ids_of_prices("AAPL").sole

      %w[shared=live shared[]=live shared[listed_state][]=live].each do |shared|
        expect(updates("/live-prices?symbols=AAPL,TSLA&#{shared}").slice("listed_state", apple)).to eq(apple => "$110.00 Live"), shared
      end
    end

    it "stays above a page left open, where a price followed by trades after the close says its own", :aggregate_failures do
      get "/instruments"
      travel_to Time.utc(2026, 12, 23, 23)
      publish(closing_quote("AAPL", price: 101.0, extended: extended_hours(:after, price: 101.5, at: 1.minute.ago)))

      expect(next_answer.values_at(*ids_of_prices("AAPL")).sole).to start_with("$101.00 Close Dec 23 After hours $101.50")
      get "/instruments/AAPL"
      expect(response.parsed_body.at_css("#live_quote").text.squish).not_to include("Close Dec 23 After hours")
    end

    def ids_of_prices(*symbols) = symbols.map { |symbol| "live_price_asset_#{Asset.find_by_symbol(symbol).id}" }
  end

  it "follows a member's own watchlist, in their order", :aggregate_failures do
    user = create(:user)
    %w[TSLA AAPL].each { |symbol| create(:watchlist_item, user: user, asset: Asset.find_by_symbol(symbol)) }
    publish(live_quote("AAPL", price: 102.5))
    login_as(user, scope: :user)
    get "/watchlist"

    expect(rows.map { |symbol, price, _| [symbol, price] })
      .to eq([["TSLA", "$100.00 Close Dec 22"], ["AAPL", "$102.50 Live"]])
    expect(followed_symbols).to eq(%w[TSLA AAPL])
  end

  it "keeps the state above an open watchlist out of its rows", :aggregate_failures do
    user = create(:user)
    %w[TSLA AAPL].each { |symbol| create(:watchlist_item, user: user, asset: Asset.find_by_symbol(symbol)) }
    login_as(user, scope: :user)
    publish(asked: %w[TSLA AAPL])
    get "/watchlist"

    expect(price_headers).to eq(["Price Close Dec 22"])
    expect(next_answer.select { |id, _| id.include?("price") }.values).to eq(["$100.00"] * 2)
  end

  it "draws the day of each watched asset, on the page and at each update", :aggregate_failures do
    user = create(:user)
    %w[TSLA AAPL].each { |symbol| create(:watchlist_item, user: user, asset: Asset.find_by_symbol(symbol)) }
    publish(live_quote("AAPL", price: 102.5, points: [30, 20, 10].map { |ago| [ago.minutes.ago.to_i, 100 + ago] }))
    login_as(user, scope: :user)
    get "/watchlist"

    expect(response.parsed_body.css(".asset-table-row").map { |row| row.css(".day-line polyline").size }).to eq([0, 1])
    expect(main_text).to include("Prices follow the markets while they are open.", "In the small charts, the dashed line is the price each change starts from.")

    get followed_address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(response.body.scan("<polyline").size).to eq(1)
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["TSLA"], day: true)
  end

  it "leaves the day out of the other lists, on the page and at each update", :aggregate_failures do
    publish(live_quote("AAPL", price: 102.5, points: [30, 20, 10].map { |ago| [ago.minutes.ago.to_i, 100 + ago] }))
    get "/instruments"
    expect(response.parsed_body.css(".asset-table-row .market-day")).to be_empty

    get followed_address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(response.body).to include("$102.50")
    expect(response.body).not_to include("market-day")
  end

  it "draws the past year alone in a watchlist of daily closes", :aggregate_failures do
    Flipper.disable(:live_quotes)
    user = create(:user)
    apple = Asset.find_by_symbol("AAPL")
    seed_asset_values(apple, [Date.new(2025, 12, 23), Date.new(2026, 12, 22)]) { |_date, i| { close: [50, 100][i] } }
    create(:watchlist_item, user: user, asset: apple)
    login_as(user, scope: :user)
    get "/watchlist"

    expect(main_text).to include("Prices are daily closes", "+100.0%")
    expect(response.parsed_body.css(".day-chart-line").map { it.ancestors("td").first["class"] }).to eq(["asset-table-year"])
  end

  describe "the answer to a list" do
    it "updates the price and the change of the assets that have one", :aggregate_failures do
      apple = Asset.find_by_symbol("AAPL")
      publish(live_quote("AAPL", price: 102.5), live_quote("MSFT"))

      expect(updates("/fr/live-prices?symbols=AAPL,TSLA"))
        .to eq("live_price_asset_#{apple.id}" => "102,50 $ En direct", "live_change_asset_#{apple.id}" => "▲ +2,50 %")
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
        .to eq("live_price_asset_#{apple.id}" => "$104.50 Close Dec 23", "live_change_asset_#{apple.id}" => "▲ +4.50%")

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

        expect(updates("/live-prices?symbols=AAPL").values).to eq(["$100.00 Close Dec 22", "▲ +1.50%"])
      end
    end

    it "waits for the prices on their way to redraw the rows that have none", :aggregate_failures do
      publish(asked: %w[AAPL])
      expect(updates("/live-prices?symbols=AAPL,TSLA")).to be_empty

      publish(live_quote("TSLA"))
      expect(updates("/live-prices?symbols=AAPL,TSLA").values).to contain_exactly("$100.00 Close Dec 22", "▲ +1.50%", "$110.00 Live", "▲ +10.00%")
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

    describe "a trade outside the session" do
      let(:closing) { Time.utc(2026, 12, 23, 21) }

      before do
        travel_to closing + 2.hours
        publish(live_quote("AAPL", price: 102.5, at: closing, opens_at: closing - 6.5.hours, closes_at: closing,
                                   extended: extended_hours(:after, price: 101.5, at: 1.minute.ago)))
      end

      it "takes the place of the close's date, and leaves the day's change alone", :aggregate_failures do
        expect(updates("/live-prices?symbols=AAPL").values).to eq(["$102.50 After hours $101.50 -0.98%", "▲ +2.50%"])
        expect(updates("/fr/live-prices?symbols=AAPL").values.first).to eq("102,50 $ Hors séance 101,50 $ -0,98 %")
        expect(response.headers["X-Next-Update"]).to eq("60")
      end

      it "has no direction either at the price of the close" do
        travel 1.second
        publish(live_quote("AAPL", price: 102.5, at: closing, opens_at: closing - 6.5.hours, closes_at: closing,
                                   extended: extended_hours(:after, price: 102.5, at: 1.minute.ago)))
        updates("/live-prices?symbols=AAPL")

        expect(response.body).to include('<span class="unchanged">0.00%</span>')
      end

      it "leaves again for the close's date on another day, which the line doesn't tell" do
        travel_to Time.utc(2026, 12, 24, 5, 1)
        publish(live_quote("AAPL", price: 102.5, at: closing, opens_at: closing - 6.5.hours, closes_at: closing,
                                   extended: extended_hours(:after, price: 101.5, at: 5.hours.ago)))

        expect(updates("/live-prices?symbols=AAPL").values.first).to eq("$102.50 Close Dec 23")
      end

      it "leaves half an hour later, as it may have moved, and the closing price stays", :aggregate_failures do
        travel 29.minutes
        expect(updates("/live-prices?symbols=AAPL").values.first).to include("After hours $101.50")

        travel 2.minutes
        get "/"
        expect(rows.first).to eq(["AAPL", "$102.50 Close Dec 23", "▲ +2.50%"])
      end

      it "stays if it was the last one of the evening" do
        travel_to extended_hours.closes_at + 1.minute
        publish(live_quote("AAPL", price: 102.5, at: closing, opens_at: closing - 6.5.hours, closes_at: closing,
                                   extended: extended_hours(:after, price: 101.0, at: 2.minutes.ago)))
        travel 3.hours

        expect(updates("/live-prices?symbols=AAPL").values.first).to eq("$102.50 After hours $101.00 -1.46%")
      end

      it "is asked for again after a minute", :aggregate_failures do
        travel 51.seconds
        updates("/live-prices?symbols=AAPL")

        expect(RefreshLiveQuotesJob).to have_been_enqueued.with(%w[AAPL], day: false)
      end

      it "stays out of a list that only follows the session, which waits longer", :aggregate_failures do
        travel 51.seconds

        expect(updates("/live-prices?symbols=AAPL&extended_hours=false").values.first).to eq("$102.50 Close Dec 23")
        expect(RefreshLiveQuotesJob).not_to have_been_enqueued
        expect(response.headers["X-Next-Update"]).to eq("300")
      end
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
      expect(response.headers["X-Next-Update"]).to eq("0")
      expect(RefreshLiveQuotesJob).not_to have_been_enqueued
    end

    it "refuses a request without symbols" do
      updates("/live-prices")

      expect(response).to have_http_status(:bad_request)
    end
  end
end
