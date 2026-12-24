# frozen_string_literal: true

require "rails_helper"

# Expected values are what yfinance 1.7.0 and the retired asset_data.py stored from the same recorded answer.
RSpec.describe PriceSources::YahooChartRowsService do
  def rows_for(name, since: yahoo_since(name), now: yahoo_now(name))
    described_class.call(yahoo_chart(name), now: now, since: since)
  end

  def row_on(name, date, **)
    rows_for(name, **).find { |row| row[:date] == date }
  end

  describe ".call" do
    it "dates each bar by its session in the exchange's zone" do
      expect(rows_for("pg_dividend").pluck(:date))
        .to eq(%w[2026-10-19 2026-10-20 2026-10-21 2026-10-22 2026-10-23 2026-10-26 2026-10-27 2026-10-28
                  2026-10-29 2026-10-30].map { |date| Date.parse(date) })
    end

    it "adjusts a bar before a dividend as yfinance does, the close to Yahoo's adjusted close" do
      expect(row_on("pg_dividend", Date.new(2026, 10, 19)))
        .to eq(date: Date.new(2026, 10, 19), open: 156.8317630554672, high: 157.44769593305367,
               low: 155.97741823934118, close: 156.6529541015625, volume: 10_091_100, dividends: 0.0,
               stock_splits: 0.0, currency: "USD")
    end

    it "puts the dividend on its ex-date, from which bars need no adjusting" do
      expect(row_on("pg_dividend", Date.new(2026, 10, 23))).to include(open: 164.0, close: 161.02000427246094,
                                                                       dividends: 1.089)
    end

    it "puts a split's ratio on its date" do
      expect(row_on("ctva_split", Date.new(2026, 10, 1))).to include(stock_splits: 6.665, open: 14.4399995803833)
    end

    it "converts pence to pounds, dividends included" do
      expect(row_on("eqqq_pence", Date.new(2026, 9, 10)))
        .to include(open: 531.03, close: 527.97, dividends: 0.28918700999999997, currency: "GBP")
    end

    it "converts cents to dollars" do
      expect(row_on("ct_cents", Date.new(2026, 10, 29))).to include(close: 0.785, currency: "USD")
    end

    it "drops a bar Yahoo sent without any data" do
      expect(rows_for("ct_cents").pluck(:date).last).to eq(Date.new(2026, 11, 5))
    end

    it "dates bars on either side of a clock change in the exchange's zone" do
      expect(rows_for("eurusd_dst").pluck(:date).values_at(4, 5)).to eq([Date.new(2026, 10, 23), Date.new(2026, 10, 26)])
    end

    it "leaves out the session still trading" do
      expect(rows_for("btc_live", since: nil).pluck(:date).last).to eq(Date.new(2026, 11, 6))
    end

    it "starts at the since date in the exchange's zone, though the request opened a day earlier" do
      expect(rows_for("ctva_split").first[:date]).to eq(Date.new(2026, 9, 24))
    end

    %w[ctva_split ai_paris eurusd_dst].each do |name|
      it "trims its day-early window to Yahoo's answer for yfinance's own window (#{name})" do
        expect(rows_for(name)).to eq(rows_for("#{name}_yfinance_window", since: nil, now: yahoo_now(name)))
      end
    end

    context "with only the session still trading" do
      it "returns no rows, as the window holds no finished bar" do
        expect(rows_for("btc_live", since: Date.new(2026, 11, 7))).to be_empty
      end
    end

    context "with no bar in the window" do
      it "returns no rows" do
        expect(rows_for("aapl_sunday")).to be_empty
      end

      it "returns no rows though a bar came back from before the since date" do
        expect(rows_for("aapl_weekend")).to be_empty
      end
    end

    describe "Yahoo's quirks" do
      let(:meta) { yahoo_chart("aapl")["meta"] }
      let(:saturday) { Time.utc(2026, 11, 7) }

      def bar(time, close, volume: 1000, adjclose: close)
        { stamp: time.to_i, close: close, volume: volume, adjclose: adjclose }
      end

      def chart(bars, dividends: {})
        prices = bars.pluck(:close)
        { "meta" => meta, "timestamp" => bars.pluck(:stamp),
          "events" => { "dividends" => dividends.to_h { |time, amount| [time.to_i.to_s, { "amount" => amount, "date" => time.to_i }] } },
          "indicators" => { "quote" => [{ "open" => prices, "high" => prices, "low" => prices, "close" => prices,
                                          "volume" => bars.pluck(:volume) }],
                            "adjclose" => [{ "adjclose" => bars.pluck(:adjclose) }] } }
      end

      it "keeps the later of two rows Yahoo sends for the last day" do
        rows = described_class.call(chart([bar(Time.utc(2026, 11, 5, 14, 30), 100.0), bar(Time.utc(2026, 11, 6, 14, 30), 101.0),
                                           bar(Time.utc(2026, 11, 6, 20, 59), 101.5, volume: 1200)]), now: saturday)
        expect(rows.map { |row| row.values_at(:date, :close, :volume) })
          .to eq([[Date.new(2026, 11, 5), 100.0, 1000], [Date.new(2026, 11, 6), 101.5, 1200]])
      end

      it "moves a bar stamped at 23:00 in the exchange's zone to the next day" do
        rows = described_class.call(chart([bar(Time.utc(2026, 11, 4, 14, 30), 100.0), bar(Time.utc(2026, 11, 6, 4), 101.0)]),
                                    now: saturday)
        expect(rows.pluck(:date)).to eq([Date.new(2026, 11, 4), Date.new(2026, 11, 6)])
      end

      it "leaves out a bar stamped at the end of the request" do
        rows = described_class.call(chart([bar(Time.utc(2026, 11, 6, 14, 30), 101.0), bar(saturday, 102.0)]), now: saturday)
        expect(rows.map { |row| row.values_at(:date, :close) }).to eq([[Date.new(2026, 11, 6), 101.0]])
      end

      it "drops a dividend dated before the first bar" do
        rows = described_class.call(chart([bar(Time.utc(2026, 11, 5, 14, 30), 100.0), bar(Time.utc(2026, 11, 6, 14, 30), 101.0)],
                                          dividends: { Time.utc(2026, 11, 3, 13, 30) => 0.5 }), now: saturday)
        expect(rows.pluck(:dividends)).to eq([0.0, 0.0])
      end

      it "gives a dividend past the last bar a row of its own, without prices" do
        rows = described_class.call(chart([bar(Time.utc(2026, 11, 5, 14, 30), 100.0)],
                                          dividends: { Time.utc(2026, 11, 6, 13, 30) => 0.5 }), now: saturday)
        expect(rows.last).to eq(date: Date.new(2026, 11, 6), open: nil, high: nil, low: nil, close: nil, volume: 0,
                                dividends: 0.5, stock_splits: 0.0, currency: "USD")
      end

      it "keeps a dividend paid in another currency at Yahoo's amount, as yfinance 1.7.0 does" do
        foreign = chart([bar(Time.utc(2026, 11, 5, 14, 30), 100.0)], dividends: { Time.utc(2026, 11, 5, 13, 30) => 0.42 })
        foreign["events"]["dividends"].each_value { |event| event["currency"] = "EUR" }
        expect(described_class.call(foreign, now: saturday).sole[:dividends]).to eq(0.42)
      end

      describe "a bar sent without its close" do
        let(:meta) { super().merge("regularMarketPrice" => 341.54, "regularMarketTime" => Time.utc(2026, 11, 6, 21).to_i) }
        let(:friday) { bar(Time.utc(2026, 11, 6, 14, 30), 345.0) }

        def rows_without_close(bars, now: saturday)
          answer = chart(bars)
          answer["indicators"]["quote"][0]["close"] = [*bars[..-2].pluck(:close), nil]
          answer["indicators"]["adjclose"][0]["adjclose"] = [*bars[..-2].pluck(:adjclose), nil]
          yield answer if block_given?
          described_class.call(answer, now: now)
        end

        it "takes the last regular price of the same session, and leaves the other bars alone" do
          rows = rows_without_close([bar(Time.utc(2026, 11, 5, 14, 30), 340.0, adjclose: 339.0), friday])
          expect(rows.map { |row| row.values_at(:date, :open, :close) })
            .to eq([[Date.new(2026, 11, 5), 339.0, 339.0], [Date.new(2026, 11, 6), 345.0, 341.54]])
        end

        it "converts the quoted price from pence too" do
          meta["currency"] = "GBp"
          expect(rows_without_close([friday]).sole.values_at(:open, :close)).to eq([3.45, 3.4154])
        end

        it "reads the day of the last price in the exchange's zone" do
          meta["regularMarketTime"] = Time.utc(2026, 11, 7, 1, 4).to_i
          expect(rows_without_close([friday], now: saturday + 1.day).sole[:close]).to eq(341.54)
        end

        it "stays without a close if the last price is far from the day's range, as before a split" do
          meta["regularMarketPrice"] = 690.0
          expect(rows_without_close([friday]).sole).to include(open: nil, close: nil, volume: 1000)
        end

        it "takes a last price up to 2% outside the day's range, above or below", :aggregate_failures do
          { 356.9 => 356.9, 357.1 => nil, 333.3 => 333.3, 333.1 => nil }.each do |last_price, close|
            meta["regularMarketPrice"] = last_price
            row = rows_without_close([friday]) do |answer|
              answer["indicators"]["quote"][0].merge!("low" => [340.0], "high" => [350.0])
            end.sole
            expect(row[:close]).to eq(close)
          end
        end

        it "never replaces a close the source sent" do
          expect(described_class.call(chart([friday]), now: saturday).sole[:close]).to eq(345.0)
        end

        it "stays without a close if the last price is from another session" do
          meta["regularMarketTime"] = Time.utc(2026, 11, 5, 21).to_i
          expect(rows_without_close([friday]).sole).to include(open: nil, close: nil, volume: 1000)
        end

        it "stays without a close if the answer has no last price" do
          meta.delete("regularMarketPrice")
          expect(rows_without_close([friday]).sole).to include(open: nil, close: nil, volume: 1000)
        end

        it "makes no bar from the last price alone" do
          rows = rows_without_close([bar(Time.utc(2026, 11, 5, 14, 30), 340.0), friday.merge(volume: nil)]) do |answer|
            %w[open high low].each { |field| answer["indicators"]["quote"][0][field][-1] = nil }
          end
          expect(rows.sole[:date]).to eq(Date.new(2026, 11, 5))
        end

        it "still leaves out the session while it trades" do
          noon = Time.utc(2026, 11, 6, 17)
          meta.merge!("regularMarketTime" => noon.to_i, "currentTradingPeriod" => {
            "regular" => { "start" => Time.utc(2026, 11, 6, 14, 30).to_i, "end" => Time.utc(2026, 11, 6, 21).to_i }
          })
          expect(rows_without_close([bar(Time.utc(2026, 11, 5, 14, 30), 340.0), friday], now: noon + 60).pluck(:date))
            .to eq([Date.new(2026, 11, 5)])
        end
      end

      it "leaves out prices an infinite adjusted close would make" do
        rows = described_class.call(chart([bar(Time.utc(2026, 11, 5, 14, 30), 100.0, adjclose: Float::INFINITY)]),
                                    now: saturday)
        expect(rows.sole.values_at(:open, :close, :volume)).to eq([nil, nil, 1000])
      end
    end
  end
end
