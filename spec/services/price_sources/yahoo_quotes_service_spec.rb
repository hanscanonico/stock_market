# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooQuotesService do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to Time.utc(2026, 12, 23, 20, 24, 3) }

  let(:http) { instance_double(PriceSources::ImpersonatedHttpService) }
  let(:meta) do
    { "currency" => "USD", "regularMarketPrice" => 342.25, "chartPreviousClose" => 341.5, "regularMarketTime" => 1_798_057_441,
      "exchangeTimezoneName" => "America/New_York",
      "currentTradingPeriod" => { "regular" => { "start" => 1_798_036_200, "end" => 1_798_059_600 } } }
  end

  def answer(status: 200, **metas)
    result = metas.map { |symbol, given| { "symbol" => symbol, "response" => [{ "meta" => given }] } }
    respond_with({ "spark" => { "result" => result, "error" => nil } }.to_json, status: status)
  end

  def respond_with(body, status: 200)
    allow(http).to receive(:get).and_return(PriceSources::ImpersonatedHttpService::Response.new(status: status, body: body))
  end

  def quotes(*symbols) = described_class.call(symbols: symbols, http: http)

  it "reads the price, the previous close and the session", :aggregate_failures do
    answer("AAPL" => meta)
    quote = quotes("AAPL").sole

    expect(quote).to have_attributes(symbol: "AAPL", price: 342.25, previous_close: 341.5, zone: "America/New_York")
    expect(quote.at).to eq(Time.utc(2026, 12, 23, 20, 24, 1))
    expect(quote.opens_at).to eq(Time.utc(2026, 12, 23, 14, 30))
    expect(quote.closes_at).to eq(Time.utc(2026, 12, 23, 21))
  end

  it "reads the volume so far, which some instruments don't have", :aggregate_failures do
    answer("AAPL" => meta.merge("regularMarketVolume" => 24_380_300), "EURUSD=X" => meta)

    expect(quotes("AAPL", "EURUSD=X").map(&:volume)).to eq([24_380_300, nil])
  end

  describe "the previous close" do
    let(:stale) do
      { "regularMarketPrice" => 7378.44, "chartPreviousClose" => 7349.16, "regularMarketChangePercent" => 0.825,
        "fulldayPrice" => 7378.44, "fulldayChange" => 60.37, "fulldayChangePercent" => 0.825 }
    end
    let(:closed_share) { { "regularMarketPrice" => 342.43, "chartPreviousClose" => 341.54, "regularMarketChangePercent" => 0.261 } }

    def previous_close(**fields)
      answer("AAPL" => meta.merge(fields.stringify_keys))
      quotes("AAPL").sole.previous_close
    end

    it "is that of the last session for an index whose chart starts from an older one" do
      expect(previous_close(**stale)).to be_within(0.0001).of(7318.07)
    end

    it "is in pounds for a share quoted in pence" do
      expect(previous_close(**stale, currency: "GBp")).to be_within(0.0001).of(73.1807)
    end

    it "is the chart's while a share trades after hours" do
      expect(previous_close(**closed_share, fulldayPrice: 343.69, fulldayChange: 1.26, fulldayChangePercent: 0.368)).to eq(341.54)
    end

    it "is the chart's while a share trades after hours at its closing price" do
      expect(previous_close(**closed_share, fulldayPrice: 342.43, fulldayChange: 0.0, fulldayChangePercent: 0.0)).to eq(341.54)
    end

    it "is the chart's for a coin, whose day change covers 24 hours" do
      expect(previous_close(**stale, exchangeTimezoneName: "UTC")).to eq(7349.16)
    end

    it "is the chart's without a change of the day" do
      expect(previous_close(**stale, fulldayPrice: nil, fulldayChange: nil, fulldayChangePercent: nil)).to eq(7349.16)
    end
  end

  it "asks for all the symbols at once, and gives up quickly" do
    answer("AAPL" => meta, "^GSPC" => meta)
    quotes("^GSPC", "AAPL")

    expect(http).to have_received(:get)
      .with(described_class::SPARK_URL, params: { symbols: "^GSPC,AAPL", range: "1d", interval: "1d" }, timeout: 5).once
  end

  it "finds nothing for symbols that are all unknown" do
    error = { code: "Not Found", description: "No data found for spark symbols" }
    respond_with({ spark: { result: nil, error: error } }.to_json, status: 404)

    expect(quotes("HOLX")).to eq([])
  end

  it "takes any other refusal for a failure", :aggregate_failures do
    respond_with({ spark: { result: nil, error: { code: "Bad Request" } } }.to_json, status: 404)
    expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /unreadable/)

    answer(status: 500)
    expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /500/)
  end

  describe "the day's prices" do
    let(:day) do
      { "meta" => meta.merge("regularMarketDayLow" => 340.4, "regularMarketDayHigh" => 343.1), "timestamp" => [1_798_036_200, 1_798_036_500, 1_798_036_800],
        "indicators" => { "quote" => [{ "close" => [342.0, nil, 343.0] }] } }
    end

    before { respond_with({ "spark" => { "result" => [{ "symbol" => "AAPL", "response" => [day] }] } }.to_json) }

    it "come every five minutes, without the empty ones", :aggregate_failures do
      quote = described_class.call(symbols: ["AAPL"], day: true, http: http).sole

      expect(quote).to have_attributes(points: [[1_798_036_200, 342.0], [1_798_036_800, 343.0]], drawn_at: quote.fetched_at)
      expect(http).to have_received(:get).with(anything, hash_including(params: hash_including(interval: "5m")))
    end

    it "are in pounds for a share quoted in pence" do
      day["meta"] = day["meta"].merge("currency" => "GBp")
      respond_with({ "spark" => { "result" => [{ "symbol" => "SHEL.L", "response" => [day] }] } }.to_json)

      expect(described_class.call(symbols: ["SHEL.L"], day: true, http: http).sole.points.map(&:last)).to eq([3.42, 3.43])
    end

    describe "with trades outside the session" do
      let(:closed) { 1_798_059_601 }
      let(:pre) { { "start" => 1_798_016_400, "end" => 1_798_036_200 } }
      let(:post) { { "start" => 1_798_059_600, "end" => 1_798_074_000 } }

      before do
        periods = { "currentTradingPeriod" => meta["currentTradingPeriod"].merge("pre" => pre, "post" => post),
                    "tradingPeriods" => { "pre" => [[pre]], "post" => [[post]] } }
        day["meta"] = day["meta"].merge("hasPrePostMarketData" => true, "regularMarketTime" => closed, **periods)
        travel_to Time.zone.at(closed + 3.hours)
      end

      def quote_after(*trades)
        prices = { pre["start"] => 341.0, pre["end"] => 342.0, closed - 301 => 342.4, **trades.to_h }
        day.merge!("timestamp" => prices.keys, "indicators" => { "quote" => [{ "close" => prices.values }] })
        respond_with({ "spark" => { "result" => [{ "symbol" => "AAPL", "response" => [day] }] } }.to_json)
        described_class.call(symbols: ["AAPL"], day: true, http: http).sole
      end

      it "keep them out of the session's prices" do
        expect(quote_after([closed + 60, 343.5]).points.map(&:last)).to eq([342.0, 342.4])
      end

      it "give the last one, with its hours", :aggregate_failures do
        after_hours = quote_after([closed + 60, 343.5], [closed + 7200, 342.65]).extended

        expect(after_hours).to have_attributes(price: 342.65, at: Time.zone.at(closed + 7200), session: :after)
        expect(after_hours).to have_attributes(opens_at: Time.utc(2026, 12, 23, 9), closes_at: Time.utc(2026, 12, 24, 1))
      end

      it "give the hours alone until the first one after the close" do
        expect(quote_after.extended).to have_attributes(price: nil, at: nil, session: nil)
      end

      it "leave no price for the session if the answer has the morning alone", :aggregate_failures do
        morning = pre.transform_values { |at| at + 1.day.to_i }
        day["meta"]["tradingPeriods"] = { "pre" => [[morning]], "regular" => [[]], "post" => [[]] }
        day.merge!("timestamp" => [morning["start"]], "indicators" => { "quote" => [{ "close" => [343.1] }] })
        respond_with({ "spark" => { "result" => [{ "symbol" => "AAPL", "response" => [day] }] } }.to_json)
        quote = described_class.call(symbols: ["AAPL"], day: true, http: http).sole

        expect(quote).to have_attributes(price: 342.25, points: [], at: Time.zone.at(closed))
        expect(quote.extended).to have_attributes(price: 343.1, session: :before)
      end

      context "with the current price alone, before the opening" do
        let(:morning) { { "start" => 1_798_102_800, "end" => 1_798_122_600 } }

        before { day["meta"]["currentTradingPeriod"]["pre"] = morning }

        def before_the_opening(current, change: 0.403, at: morning["start"] + 3.hours)
          travel_to Time.zone.at(at)
          day["meta"].merge!("fulldayPrice" => current, "fulldayChangePercent" => change)
          quote_after([closed + 7200, 342.6499939]).extended
        end

        it "give it, as of now" do
          expect(before_the_opening(343.63)).to have_attributes(price: 343.63, at: Time.utc(2026, 12, 24, 12), session: :before)
        end

        it "give the last evening's trade until the morning's first one", :aggregate_failures do
          [[342.65, 0.0], [343.8, 0.0], [342.25, 0.0], [342.25, -999_999.0], [nil, nil]].each do |current, change|
            expect(before_the_opening(current, change: change)).to have_attributes(price: 342.6499939, at: Time.zone.at(closed + 7200), session: :after)
          end
        end

        it "give a fall, and a price whose change is unknown", :aggregate_failures do
          [-0.155, -999_999.0].each do |change|
            expect(before_the_opening(341.72, change: change)).to have_attributes(price: 341.72, session: :before)
          end
        end

        it "give a morning's trade at the evening's price" do
          expect(before_the_opening(342.65, change: 0.117)).to have_attributes(price: 342.65, session: :before)
        end

        it "leave out the prices of the night and of the session", :aggregate_failures do
          [morning["start"] - 1, morning["end"]].each do |at|
            expect(before_the_opening(343.63, at: at)).to have_attributes(price: 342.6499939, session: :after)
          end
        end
      end

      it "are asked for with the day" do
        quote_after
        expect(http).to have_received(:get).with(anything, hash_including(params: hash_including(includePrePost: true)))
      end

      describe "in a list's answer, which has no trades" do
        def listed(at, change: 0.117, **fields)
          travel_to at
          day["meta"].merge!("fulldayPrice" => 342.65, "fulldayChangePercent" => change, **fields.stringify_keys)
          answer("AAPL" => day["meta"])
          quotes("AAPL").sole.extended
        end

        it "give the current price as of now, in the evening and in the morning", :aggregate_failures do
          evening = Time.utc(2026, 12, 23, 23)
          morning = Time.utc(2026, 12, 23, 12)

          expect(listed(evening)).to have_attributes(price: 342.65, at: evening, session: :after, closes_at: Time.utc(2026, 12, 24, 1))
          expect(listed(morning)).to have_attributes(price: 342.65, at: morning, session: :before, opens_at: Time.utc(2026, 12, 23, 9))
        end

        it "give the hours alone without a trade, in the session and at night", :aggregate_failures do
          [[Time.utc(2026, 12, 23, 23), 0.0], [Time.utc(2026, 12, 23, 16), 0.117], [Time.utc(2026, 12, 24, 2), 0.117]].each do |at, change|
            expect(listed(at, change: change)).to have_attributes(price: nil, at: nil, session: nil, closes_at: Time.utc(2026, 12, 24, 1))
          end
        end

        it "are nothing for a symbol that only trades in the session" do
          expect(listed(Time.utc(2026, 12, 23, 23), hasPrePostMarketData: false)).to be_nil
        end
      end
    end

    it "have no trades outside the session for most symbols" do
      day["meta"] = day["meta"].merge("tradingPeriods" => [[{ "start" => 1_798_036_200, "end" => 1_798_059_600 }]])
      respond_with({ "spark" => { "result" => [{ "symbol" => "^GSPC", "response" => [day] }] } }.to_json)

      expect(described_class.call(symbols: ["^GSPC"], day: true, http: http).sole.extended).to be_nil
    end

    it "stay out of a list's quotes" do
      expect(quotes("AAPL").sole).to have_attributes(points: nil, drawn_at: nil, low: 340.4, high: 343.1)
    end
  end

  it "never dates a price in the future" do
    answer("AAPL" => meta.merge("regularMarketTime" => 10.minutes.from_now.to_i))

    expect(quotes("AAPL").sole.at).to eq(Time.current)
  end

  it "leaves no closed minute before midnight for a coin", :aggregate_failures do
    midnight = Time.utc(2026, 12, 24)
    answer("BTC-USD" => meta.merge("regularMarketTime" => (midnight - 15.seconds).to_i, "exchangeTimezoneName" => "UTC",
                                   "currentTradingPeriod" => { "regular" => { "start" => midnight.to_i - 1.day, "end" => midnight.to_i - 60 } }))
    travel_to midnight + 20.seconds
    coin = quotes("BTC-USD").sole

    expect(coin.status(Time.current)).to eq(:live)
    expect(coin.status(5.minutes.from_now)).to eq(:delayed)
  end

  {
    "gold on a Friday" => ["America/New_York", "2026-12-18 00:00", "2026-12-18 23:59", Time.utc(2026, 12, 18, 22, 30)],
    "gold on a Thursday" => ["America/New_York", "2026-12-17 00:00", "2026-12-17 23:59", Time.utc(2026, 12, 18, 5)],
    "a currency on a Friday" => ["Europe/London", "2026-12-18 00:00", "2026-12-18 23:59", Time.utc(2026, 12, 18, 22, 30)],
    "a currency on a Friday between the clock changes of New York and London" =>
      ["Europe/London", "2026-03-13 00:00", "2026-03-13 23:59", Time.utc(2026, 3, 13, 21, 30)],
    "a currency on a Monday" => ["Europe/London", "2026-12-21 00:00", "2026-12-21 23:59", Time.utc(2026, 12, 22)],
    "a coin on a Friday" => ["UTC", "2026-12-18 00:00", "2026-12-18 23:59", Time.utc(2026, 12, 19)],
    "a coin on a Saturday" => ["UTC", "2026-12-19 00:00", "2026-12-19 23:59", Time.utc(2026, 12, 20)],
    "a share in Paris on Christmas Eve" => ["Europe/Paris", "2026-12-24 09:00", "2026-12-24 17:30", Time.utc(2026, 12, 24, 13, 5)],
    "a share in Paris the day before" => ["Europe/Paris", "2026-12-23 09:00", "2026-12-23 17:30", Time.utc(2026, 12, 23, 16, 30)],
    "a share in Amsterdam on New Year's Eve" =>
      ["Europe/Amsterdam", "2026-12-31 09:00", "2026-12-31 17:30", Time.utc(2026, 12, 31, 13, 5)],
    "an index in Brussels on Christmas Eve" => ["Europe/Brussels", "2026-12-24 09:00", "2026-12-24 17:40", Time.utc(2026, 12, 24, 13, 5)],
    "an index in Madrid on New Year's Eve" => ["Europe/Madrid", "2026-12-31 09:00", "2026-12-31 17:30", Time.utc(2026, 12, 31, 13)],
    "a share in Frankfurt on December 30" => ["Europe/Berlin", "2026-12-30 09:00", "2026-12-30 17:30", Time.utc(2026, 12, 30, 13)],
    "an index in Toronto on Christmas Eve" => ["America/Toronto", "2026-12-24 09:30", "2026-12-24 16:00", Time.utc(2026, 12, 24, 18)],
    "an index in Toronto on New Year's Eve" => ["America/Toronto", "2026-12-31 09:30", "2026-12-31 16:00", Time.utc(2026, 12, 31, 21)],
    "a share on a Friday" => ["America/New_York", "2026-12-18 09:30", "2026-12-18 16:00", Time.utc(2026, 12, 18, 21)]
  }.each do |instrument, (zone, opening, ending, closing)|
    it "knows the end of the session for #{instrument}" do
      start, finish = [opening, ending].map { ActiveSupport::TimeZone[zone].parse(it).to_i }
      answer("GC=F" => meta.merge("exchangeTimezoneName" => zone, "currentTradingPeriod" => { "regular" => { "start" => start, "end" => finish } }))

      expect(quotes("GC=F").sole.closes_at).to eq(closing)
    end
  end

  it "ends a short session in Paris at the hour the pages give", :aggregate_failures do
    ParisSession::EARLY_CLOSES.each do |day|
      session = ParisSession.new(day)
      hours = { "start" => session.opens_at.to_i, "end" => (session.opens_at + 8.5.hours).to_i }
      answer("MC.PA" => meta.merge("exchangeTimezoneName" => "Europe/Paris", "currentTradingPeriod" => { "regular" => hours }))

      expect(quotes("MC.PA").sole.closes_at).to eq(session.closes_at)
    end
  end

  it "keeps gold open all day while New York's shares have a short one", :aggregate_failures do
    hours = { "pre" => [5, 14.5], "regular" => [14.5, 18], "post" => [18, 28 + (59 / 60.0)] }
    periods = hours.transform_values { |ends| %w[start end].zip(ends.map { (Time.utc(2026, 12, 24) + it.hours).to_i }).to_h }
    travel_to Time.utc(2026, 12, 24, 13)
    answer("GC=F" => meta.merge("instrumentType" => "FUTURE", "regularMarketTime" => 5.minutes.ago.to_i, "currentTradingPeriod" => periods))

    expect(quotes("GC=F").sole).to have_attributes(opens_at: Time.utc(2026, 12, 24, 5), closes_at: Time.utc(2026, 12, 25, 5))
    expect(quotes("GC=F").sole.status(Time.current)).to eq(:delayed)
  end

  it "says that Paris has closed after its short session", :aggregate_failures do
    paris = ActiveSupport::TimeZone["Europe/Paris"]
    hours = { "start" => paris.local(2026, 12, 24, 9).to_i, "end" => paris.local(2026, 12, 24, 17, 30).to_i }
    travel_to paris.local(2026, 12, 24, 15)
    answer("^FCHI" => meta.merge("exchangeTimezoneName" => "Europe/Paris", "regularMarketTime" => paris.local(2026, 12, 24, 14, 16).to_i,
                                 "currentTradingPeriod" => { "regular" => hours }))

    quote = quotes("^FCHI").sole
    expect(quote.status(Time.current)).to eq(:closed)
    expect(quote).not_to be_trading(Time.current)
  end

  describe "a Friday evening" do
    def friday(symbol, zone, last)
      opening = ActiveSupport::TimeZone[zone].local(2026, 11, 6)
      day = { "meta" => meta.merge("exchangeTimezoneName" => zone, "regularMarketTime" => last.to_i,
                                   "currentTradingPeriod" => { "regular" => { "start" => opening.to_i, "end" => (opening + 1.day).to_i - 60 } }),
              "timestamp" => (opening.to_i..last.to_i).step(300).to_a }
      day["indicators"] = { "quote" => [{ "close" => day["timestamp"].map { 342.0 } }] }
      respond_with({ "spark" => { "result" => [{ "symbol" => symbol, "response" => [day] }] } }.to_json)
      travel_to last + 1.second
      described_class.call(symbols: [symbol], day: true, http: http).sole
    end

    it "closes gold an hour after its last price", :aggregate_failures do
      gold = friday("GC=F", "America/New_York", Time.utc(2026, 11, 6, 21, 59, 59))

      expect(gold.status(Time.utc(2026, 11, 6, 22, 59))).to eq(:delayed)
      expect(gold.status(Time.utc(2026, 11, 6, 23, 1))).to eq(:closed)
      expect(gold).not_to be_trading(Time.utc(2026, 11, 6, 23, 1))
    end

    it "keeps a currency live, and its line on the chart, until its last price", :aggregate_failures do
      euro = friday("EURUSD=X", "Europe/London", Time.utc(2026, 11, 6, 22, 29, 32))
      places = LiveQuotes::DayChart.new(euro).line.split.map { it.split(",").first.to_f }

      expect(euro.status(Time.utc(2026, 11, 6, 22, 30))).to eq(:live)
      expect(places).to eq(places.uniq.sort)
      expect(euro.status(Time.utc(2026, 11, 6, 23, 1))).to eq(:closed)
    end
  end

  # As the source answered on December 27, 2026: currencies had Friday's hours until midnight in London, gold all of Sunday.
  describe "a Sunday" do
    def quoted(symbol, last:, now: last + 5.seconds, session: [2026, 12, 25])
      type, zone = symbol == "GC=F" ? ["FUTURE", "America/New_York"] : ["CURRENCY", "Europe/London"]
      opening = ActiveSupport::TimeZone[zone].local(*session)
      travel_to now
      answer(symbol => meta.merge("instrumentType" => type, "exchangeTimezoneName" => zone, "regularMarketTime" => last.to_i,
                                  "currentTradingPeriod" => { "regular" => { "start" => opening.to_i, "end" => opening.to_i + 86_340 } }))
      quotes(symbol).sole
    end

    {
      "a currency" => ["EURUSD=X", [2026, 12, 25], Time.utc(2026, 12, 27, 22), Time.utc(2026, 12, 29)],
      "a currency in summer" => ["EURUSD=X", [2026, 6, 12], Time.utc(2026, 6, 14, 21), Time.utc(2026, 6, 15, 23)],
      "a currency on the day New York changes its clocks" =>
        ["EURUSD=X", [2026, 3, 6], Time.utc(2026, 3, 8, 21), Time.utc(2026, 3, 10)],
      "a currency on the day London changes its clocks" =>
        ["EURUSD=X", [2026, 3, 27], Time.utc(2026, 3, 29, 21), Time.utc(2026, 3, 30, 23)],
      "gold" => ["GC=F", [2026, 12, 27], Time.utc(2026, 12, 27, 23), Time.utc(2026, 12, 29, 5)],
      "gold in summer" => ["GC=F", [2026, 6, 14], Time.utc(2026, 6, 14, 22), Time.utc(2026, 6, 16, 4)]
    }.each do |instrument, (symbol, session, opening, closing)|
      it "starts Monday's session in the evening for #{instrument}", :aggregate_failures do
        first = quoted(symbol, last: opening, session: session)

        expect(first).to have_attributes(opens_at: opening, closes_at: closing)
        expect(first.status(Time.current)).to eq(:live)
      end
    end

    it "leaves a currency the hours the source gives from Monday on" do
      euro = quoted("EURUSD=X", last: Time.utc(2026, 12, 28, 10), session: [2026, 12, 28])

      expect(euro).to have_attributes(opens_at: Time.utc(2026, 12, 28), closes_at: Time.utc(2026, 12, 29))
    end

    it "keeps a currency closed until its first price", :aggregate_failures do
      euro = quoted("EURUSD=X", last: Time.utc(2026, 12, 25, 22, 29, 32), now: Time.utc(2026, 12, 27, 22, 0, 5))

      expect(euro.closes_at).to eq(Time.utc(2026, 12, 25, 22, 30))
      expect(euro).not_to be_trading(Time.current)
    end

    it "keeps gold closed until 6 p.m. in New York", :aggregate_failures do
      gold = quoted("GC=F", last: Time.utc(2026, 12, 25, 21, 59, 59), now: Time.utc(2026, 12, 27, 17), session: [2026, 12, 27])

      expect(gold).not_to be_trading(Time.utc(2026, 12, 27, 22, 59))
      expect(gold.status(Time.utc(2026, 12, 27, 23, 1))).to eq(:closed)
    end
  end

  it "turns pence into pounds" do
    answer("SHEL.L" => meta.merge("currency" => "GBp", "regularMarketPrice" => 2754.5, "chartPreviousClose" => 2700.0))

    expect(quotes("SHEL.L").sole).to have_attributes(price: 27.545, previous_close: 27.0)
  end

  {
    "without a price" => { "regularMarketPrice" => nil },
    "at zero" => { "regularMarketPrice" => 0 },
    "without a previous close" => { "chartPreviousClose" => nil },
    "without a time" => { "regularMarketTime" => nil },
    "without a session" => { "currentTradingPeriod" => nil },
    "in an unknown time zone" => { "exchangeTimezoneName" => "Mars/Olympus" }
  }.each do |lack, attributes|
    it "leaves out a symbol #{lack}" do
      answer("AAPL" => meta.merge(attributes), "MSFT" => meta)

      expect(quotes("AAPL", "MSFT").map(&:symbol)).to eq(%w[MSFT])
    end
  end

  it "leaves out a symbol it didn't ask for, and one without an answer" do
    answer("AAPL" => meta, "MSFT" => nil, "OTHER" => meta)

    expect(quotes("AAPL", "MSFT").map(&:symbol)).to eq(%w[AAPL])
  end

  it "tells a refusal from a failure", :aggregate_failures do
    answer(status: 429)
    expect { quotes("AAPL") }.to raise_error(described_class::RateLimitedError)

    answer(status: 502)
    expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /502/)
  end

  ["<html>", "[]", "{}", '{"spark":null}'].each do |body|
    it "calls #{body} unreadable" do
      respond_with(body)

      expect { quotes("AAPL") }.to raise_error(PriceSources::FetchError, /unreadable/)
    end
  end

  it "takes twenty symbols in one request, and refuses more", :aggregate_failures do
    answer("T" => meta)

    expect(quotes(*("A".."T")).map(&:symbol)).to eq(%w[T])
    expect { quotes(*("A".."U")) }.to raise_error(ArgumentError, /21 symbols/)
  end
end
