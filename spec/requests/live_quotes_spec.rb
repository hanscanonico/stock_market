# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Live quotes" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:evening) { Time.utc(2026, 12, 23, 20, 15) }
  let!(:apple) do
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 22))
  end

  before { travel_to(evening) }

  def ask(path = "/instruments/AAPL/live-quote")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.text.squish
  end

  def next_update = response.headers["X-Next-Update"].to_i

  it "shows the live price beside the daily close", :aggregate_failures do
    publish(live_quote("AAPL", price: 102.5))

    expect(ask).to eq("$102.50 Live · Dec 23, 2026, 3:15 PM in New York Pause updates ▲ +2.50% since the previous close " \
                      "The statistics and the indicators below use daily closes. The latest is $100.00, on Dec 22, 2026.")
    expect(next_update).to eq(15)
  end

  it "compares the volume of the day with an average one, during the session and after it", :aggregate_failures do
    seed_asset_values(apple, Array.new(50) { |i| Date.new(2026, 12, 22) - i }) { { close: 100, volume: 43_932_138 } }
    apple.refresh_price_cache!
    publish(live_quote("AAPL", price: 102.5, volume: 12_740_320))
    expect(ask).to include("Volume so far: 12.7M, 29% of an average full day")
    expect(ask("/fr/instruments/AAPL/live-quote")).to match(/Volume depuis l'ouverture : 12[.,]7\sM, 29% d'une journée moyenne complète/)

    publish(live_quote("AAPL", price: 102.5, volume: 12_740_320, closes_at: 40.minutes.ago))
    expect(ask).to include("Volume: 12.7M, 29% of an average day")
  end

  it "says a volume too small for a whole percent is under 1%", :aggregate_failures do
    seed_asset_values(apple, Array.new(50) { |i| Date.new(2026, 12, 22) - i }) { { close: 100, volume: 43_932_138 } }
    apple.refresh_price_cache!
    publish(live_quote("AAPL", price: 102.5, volume: 200_000))

    expect(ask).to include("Volume so far: 200K, under 1% of an average full day")
    expect(ask("/fr/instruments/AAPL/live-quote")).to include("moins de 1% d'une journée moyenne complète")
  end

  describe "the day's chart" do
    let(:points) { [100.5, 101.0, 102.0].each_with_index.map { |price, i| [(evening - (30 - (i * 5)).minutes).to_i, price] } }

    it "is drawn once there are prices for it, with the day's range", :aggregate_failures do
      publish(live_quote("AAPL", price: 102.5, points: points, low: 99.5, high: 103.0))

      expect(ask).to include("Day's range: $99.50 to $103.00", "2:15 PM Previous close 4:15 PM")
      expect(response.parsed_body.at_css(".day-chart.is-positive svg")["aria-label"])
        .to eq("Price since the opening: from $100.50 at 2:15 PM to $102.50")
    end

    it "lies within the day's range, even if the source started that over since" do
      ranges = [[102.4, 102.6], [99.5, 101.0]].map do |low, high|
        publish(live_quote("AAPL", price: 102.5, points: points, low: low, high: high))
        ask[/Day's range: \S+ to \S+/]
      end

      expect(ranges).to eq(["Day's range: $100.50 to $102.60", "Day's range: $99.50 to $102.50"])
    end

    it "comes without the day's range if the source gives a low of zero" do
      publish(live_quote("AAPL", price: 102.5, points: points, low: 0.0, high: 103.0))

      expect(ask).not_to include("Day's range")
    end

    it "speaks French", :aggregate_failures do
      publish(live_quote("AAPL", price: 97.0, points: points, low: 96.5, high: 103.0))

      expect(ask("/fr/instruments/AAPL/live-quote")).to include("Entre $96.50 et $103.00 sur la séance", "14:15 Clôture précédente 16:15")
      expect(response.parsed_body.at_css(".day-chart.is-negative svg")["aria-label"])
        .to eq("Cours depuis l'ouverture\u00a0: de $100.50 (à 14:15) à $97.00")
    end

    it "is asked for if the price came for a list, and has its place kept", :aggregate_failures do
      publish(live_quote("AAPL", points: nil, drawn_at: nil))
      ask

      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["AAPL"], day: true).once
      expect(response.parsed_body.at_css(".day-chart.is-expected").text).to be_empty
      expect(next_update).to eq(1)
    end

    it "is asked for again after five minutes, and stays meanwhile", :aggregate_failures do
      publish(live_quote("AAPL", points: points, drawn_at: 6.minutes.ago))
      ask

      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["AAPL"], day: true).once
      expect(response.parsed_body.at_css(".day-chart svg")).to be_present
    end

    it "stays beside the daily close of its session, and leaves with the next one", :aggregate_failures do
      Asset.find_by_symbol("AAPL").update!(current_price: 102.6, current_price_date: evening.to_date)
      publish(live_quote("AAPL", price: 102.5, points: points, low: 99.5, high: 103.0))
      expect(ask).to include("$102.60 Daily close, Dec 23, 2026")
      expect(response.parsed_body.at_css(".day-chart svg")).to be_present
      expect(response.body).not_to include("Day's range")

      Asset.find_by_symbol("AAPL").update!(current_price_date: evening.to_date + 1)
      ask
      expect(response.parsed_body.at_css(".day-chart")).to be_nil
    end

    it "says after the opening that the line needs a few minutes, at each of its updates", :aggregate_failures do
      [6.minutes, 1.minute].each do |drawn_for|
        publish(live_quote("AAPL", points: points.first(1), opens_at: 10.minutes.ago, drawn_at: drawn_for.ago))

        expect(ask).to include("The day's line starts after a few minutes of trading.")
        expect(ask("/fr/instruments/AAPL/live-quote")).to include("La courbe du jour commence après quelques minutes de cotation.")
      end
    end

    it "keeps the colour of the change beside it once the close is stored", :aggregate_failures do
      apple.update!(current_price: 100.02, current_price_date: evening.to_date, daily_change_percent: 0.02)
      publish(live_quote("AAPL", price: 99.97, previous_close: 100.0, points: points))

      expect(ask).to include("▲ +0.02%")
      expect(response.parsed_body.at_css(".day-chart")["class"].split).to include("is-positive")
    end

    it "has its place kept after the opening, until there are prices enough" do
      room = [10.minutes, 46.minutes].map do |open_for|
        publish(live_quote("AAPL", points: points.first(1), opens_at: open_for.ago))
        ask
        response.parsed_body.at_css(".day-chart.is-expected").present?
      end

      expect(room).to eq([true, false])
    end

    it "is not asked for again and again if there is none", :aggregate_failures do
      publish(live_quote("AAPL", points: []))
      ask

      expect(RefreshLiveQuotesJob).not_to have_been_enqueued
      expect(next_update).to eq(15)
      expect(response.parsed_body.at_css(".day-chart")).to be_nil
    end
  end

  describe "a trade outside the session" do
    let(:closing) { Time.utc(2026, 12, 23, 21) }

    before { travel_to closing + 2.hours }

    def publish_closed(session: nil, session_at: closing, **trade)
      publish(live_quote("AAPL", price: 100.0, previous_close: 98.0, at: session_at, opens_at: closing - 6.5.hours, closes_at: closing,
                                 extended: extended_hours(session, **trade)))
    end

    it "stands below the closing price, with its change since and its time", :aggregate_failures do
      publish_closed(session: :after, price: 100.45, at: closing + 90.minutes)

      expect(ask).to include("$100.00 Market closed · Dec 23, 2026, 4:00 PM in New York")
      expect(ask).to include("since the previous close After hours $100.45 +0.45% from the close · Dec 23, 2026, 5:30 PM in New York")
      expect(next_update).to eq(60)
    end

    it "speaks French", :aggregate_failures do
      publish_closed(session: :after, price: 99.5, at: closing + 90.minutes)
      expect(ask("/fr/instruments/AAPL/live-quote"))
        .to include("Après la clôture $99.50 -0.50% depuis la clôture · 23 décembre 2026, 17:30 à New York")

      publish_closed(session: :before, price: 101.0, at: closing + 13.hours)
      expect(ask("/fr/instruments/AAPL/live-quote")).to include("Avant l'ouverture $101.00 +1.00%")
    end

    it "stays beside the daily close of its session, and leaves with the next one", :aggregate_failures do
      publish_closed(session: :after, price: 100.45, at: closing + 90.minutes)
      apple.update!(current_price_date: Date.new(2026, 12, 23))
      expect(ask).to include("Daily close, Dec 23, 2026", "After hours $100.45")

      apple.update!(current_price_date: Date.new(2026, 12, 24))
      expect(ask).not_to include("After hours")
    end

    it "leaves the close and its change alone if the source starts its day over before the opening", :aggregate_failures do
      apple.update!(current_price: 100, current_price_date: Date.new(2026, 12, 23), daily_change_percent: 2.04)
      travel_to closing + 13.hours
      publish(live_quote("AAPL", price: 100.0, previous_close: 100.0, at: closing, points: [],
                                 opens_at: closing + 17.5.hours, closes_at: closing + 21.hours,
                                 extended: extended_hours(:before, price: 101.0, at: closing + 13.hours - 1.minute)))

      expect(ask).to start_with("$100.00 Daily close, Dec 23, 2026")
      expect(ask).to include("+2.04% on Dec 23, 2026", "Pre-market $101.00 +1.00% from the close · Dec 24, 2026, 4:59 AM in New York")
      expect(response.parsed_body.at_css(".day-chart")).to be_nil
    end

    it "leaves once the session has a price again" do
      publish_closed(session: :before, price: 101.0, at: closing + 17.hours)
      publish_closed(session_at: closing + 18.hours)

      expect(ask).not_to include("Pre-market")
    end

    it "doesn't make the page late for the opening" do
      travel_to closing + 17.5.hours - 45.seconds
      hours = { opens_at: closing + 12.hours, closes_at: closing + 1.day }
      publish(live_quote("AAPL", at: closing, opens_at: closing + 17.5.hours, closes_at: closing + 21.hours,
                                 extended: extended_hours.with(**hours)))

      ask
      expect(next_update).to eq(45)
    end

    it "is absent while there is none, and the page still comes back for the first one", :aggregate_failures do
      publish_closed

      expect(ask).not_to include("After hours")
      expect(next_update).to eq(60)
    end
  end

  describe "the next session" do
    let(:evening) { Time.utc(2026, 12, 24, 19, 30) }
    let(:reopening) { "The next regular session opens on Monday, December 28 at 9:30 AM." }

    def publish_closed(symbol, **) = publish(live_quote(symbol, at: 90.minutes.ago, closes_at: 90.minutes.ago, **))

    it "is announced once a share's session is over, also after its close is stored", :aggregate_failures do
      publish_closed("AAPL")
      expect(ask).to include(reopening)
      expect(ask("/fr/instruments/AAPL/live-quote")).to include("La prochaine séance normale ouvre le lundi 28 décembre à 15:30, heure de Paris.")

      apple.update!(current_price_date: Date.new(2026, 12, 24))
      expect(ask).to include("Daily close, Dec 24, 2026").and include(reopening)
    end

    it "stays out of a usual session" do
      travel_to Time.utc(2026, 12, 28, 16)
      publish(live_quote("AAPL"))

      expect(ask).not_to include("regular session")
    end

    it "is that of Paris for the CAC 40 and its shares", :aggregate_failures do
      create(:index, symbol: "^FCHI", currency: "EUR")
      create(:stock, symbol: "MC.PA", currency: "EUR")
      %w[^FCHI MC.PA].each { |symbol| publish_closed(symbol, zone: "Europe/Paris") }

      expect(ask("/fr/instruments/%5EFCHI/live-quote")).to include("La prochaine séance normale ouvre le lundi 28 décembre à 09:00.")
      expect(ask("/instruments/MC.PA/live-quote")).to include("The next regular session opens on Monday, December 28 at 9:00 AM in Paris.")

      travel_to Time.utc(2026, 12, 31, 9)
      publish(live_quote("MC.PA", zone: "Europe/Paris"))
      expect(ask("/instruments/MC.PA/live-quote")).to include("Paris closes early today, at 2:05 PM.")
    end

    it "covers the US indexes, and no market with other hours or holidays" do
      markets = [["^GSPC", :index], ["^IXIC", :index], ["^VIX", :index, "America/Chicago"], ["^TNX", :interest_rate, "America/Chicago"],
                 ["GC=F", :commodity], ["HSBA.L", :stock, "Europe/London"]]
      markets.each do |symbol, type, zone|
        create(type, symbol: symbol, currency: "USD")
        publish_closed(symbol, zone: zone || "America/New_York")
      end

      announced = markets.map(&:first).select { |symbol| ask("/instruments/#{CGI.escape(symbol)}/live-quote").include?("regular session") }
      expect(announced).to eq(%w[^GSPC ^IXIC])
    end

    it "is not awaited for a share that is no longer quoted" do
      publish_closed("AAPL")
      allow(AssetTakeover).to receive(:closed).with("AAPL", on: Date.current).and_return(instance_double(AssetTakeover))

      expect(ask).not_to include("regular session")
    end
  end

  describe "the futures of an index" do
    let(:closing) { Time.utc(2026, 12, 23, 21) }

    before do
      create(:index, symbol: "^GSPC", name: "S&P 500", currency: "USD", current_price: 7300, current_price_date: Date.new(2026, 12, 22))
      travel_to closing + 16.hours
      publish(live_quote("^GSPC", price: 7378.44, previous_close: 7318.07, at: closing + 31.minutes,
                                  opens_at: closing + 17.5.hours, closes_at: closing + 21.hours,
                                  extended: extended_hours(:futures, price: 7458.6, base: 7440.0, at: 10.minutes.ago, closes_at: 1.day.from_now)))
    end

    it "stand below its close, with their change since and what they are", :aggregate_failures do
      expect(ask("/instruments/%5EGSPC/live-quote"))
        .to include("Futures +0.25% from the close · Dec 24, 2026, 7:50 AM in New York", "hints at where it may open")
      expect(next_update).to eq(60)
      expect(ask("/fr/instruments/%5EGSPC/live-quote"))
        .to include("Contrats à terme +0.25% depuis la clôture · 24 décembre 2026, 07:50 à New York", "une idée de son ouverture")
    end

    it "are a change alone in lists and above the home page", :aggregate_failures do
      expect(ask("/live-prices?symbols=%5EGSPC")).to include("7,378.44 Futures +0.25% ▲ +0.82%")
      expect(ask("/live-markets")).to include("S&P 500 7,378.44 +0.82% Futures +0.25%")
    end
  end

  it "speaks French at the French address" do
    publish(live_quote("AAPL", price: 97.0))

    expect(ask("/fr/instruments/AAPL/live-quote"))
      .to include("En direct · 23 décembre 2026, 15:15 à New York Arrêter l'actualisation ▼ -3.00% depuis la clôture précédente")
  end

  it "asks for a missing quote, shows the daily close meanwhile and comes back soon", :aggregate_failures do
    expect(ask).to include("$100.00 Daily close, Dec 22, 2026")
    expect(next_update).to eq(1)
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["AAPL"], day: true).once
  end

  it "asks for a newer quote and shows the last one meanwhile", :aggregate_failures do
    publish(live_quote("AAPL"))
    travel(11.seconds)

    expect(ask).to include("$110.00 Live")
    expect(next_update).to eq(1)
    expect(RefreshLiveQuotesJob).to have_been_enqueued.once
  end

  it "goes back to the daily close once it covers the session" do
    publish(live_quote("AAPL"))
    apple.update!(current_price: 111, current_price_date: Date.new(2026, 12, 23))

    expect(ask).to include("$111.00 Daily close, Dec 23, 2026")
  end

  it "shows the closing price until then, and waits longer", :aggregate_failures do
    publish(live_quote("AAPL", opens_at: 8.hours.ago, closes_at: 1.hour.ago, at: 1.hour.ago))

    expect(ask).to include("$110.00 Market closed · Dec 23, 2026, 2:15 PM in New York")
    expect(next_update).to eq(300)
  end

  it "comes back at the opening" do
    publish(live_quote("AAPL", opens_at: 40.seconds.from_now, closes_at: 7.hours.from_now, at: 17.hours.ago))
    ask

    expect(next_update).to eq(40)
  end

  it "comes back at once for a price that came during its own request", :aggregate_failures do
    allow(RefreshLiveQuotesJob).to receive(:perform_later) { publish(live_quote("AAPL")) }

    expect(ask).to include("$100.00 Daily close")
    expect(next_update).to eq(1)
  end

  it "gives a symbol the source doesn't know a minute" do
    publish(asked: ["AAPL"])
    ask

    expect(next_update).to eq(60)
  end

  it "shows the day's change of an asset without a price" do
    apple.update!(current_price: nil, current_price_date: nil, daily_change_percent: 1.25)

    expect(ask).to start_with("▲ +1.25%")
  end

  it "moves a rate in points" do
    create(:interest_rate, symbol: "^TNX", current_price: 4.5, current_price_date: Date.new(2026, 12, 22))
    publish(live_quote("^TNX", price: 4.25, previous_close: 4.5))

    expect(ask("/instruments/%5ETNX/live-quote")).to include("4.25% Live", "▼ -0.25 pt since")
  end

  it "names a city without a translation, and UTC" do
    { "Europe/Paris" => "9:15 PM in Paris", "Asia/Hong_Kong" => "4:15 AM in Hong Kong", "UTC" => "8:15 PM UTC" }.each do |zone, text|
      publish(live_quote("AAPL", zone: zone))

      expect(ask).to include(text)
    end
  end

  it "stays out of search engines" do
    ask

    expect(response.headers["X-Robots-Tag"]).to eq("noindex")
  end

  it "doesn't know an unknown asset" do
    ask("/instruments/NOPE/live-quote")

    expect(response).to have_http_status(:not_found)
  end

  describe "the instrument page" do
    it "opens on a quote that is already there" do
      publish(live_quote("AAPL"))
      get "/instruments/AAPL"

      expect(response.parsed_body.at_css("#live_quote").text.squish).to start_with("$110.00 Live")
    end

    it "never asks for one itself" do
      get "/instruments/AAPL"

      expect(RefreshLiveQuotesJob).not_to have_been_enqueued
    end
  end

  context "with the feature switched off" do
    before { Flipper.disable(:live_quotes) }

    it "shows the daily close and asks for nothing", :aggregate_failures do
      publish(live_quote("AAPL"))
      get "/instruments/AAPL"

      expect(response.body).to include("Daily close, Dec 22, 2026")
      expect(response.body).not_to include("live-quote")
    end

    it "closes the address" do
      ask

      expect(response).to have_http_status(:not_found)
    end
  end
end
