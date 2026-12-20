# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooService do
  include ActiveSupport::Testing::TimeHelpers

  subject(:source) { described_class.new(http: http) }

  let(:http) { PriceSources::FakeYahooHttp.new }
  let(:not_found) { yahoo_body("dead_symbol") }

  describe "#fetch" do
    describe "the request" do
      before { http.answer("NOPE", status: 404, body: not_found) }

      def request_for(since)
        travel_to(Time.utc(2026, 11, 6, 22)) { source.fetch(symbol: "NOPE", since: since) }
      rescue PriceSources::NoDataError
        http.requests.sole[:params]
      end

      it "asks for every daily bar since yfinance's 99-year start, with dividends and splits" do
        expect(request_for(nil)).to eq(period1: -1_328_061_600, period2: 1_794_002_400, interval: "1d",
                                       includePrePost: false, events: "div,splits")
      end

      it "opens a window on a since date a day early, before midnight in any exchange's zone" do
        expect(request_for(Date.new(2026, 10, 7))).to include(period1: 1_791_244_800, period2: 1_794_002_400)
      end
    end

    context "with an index symbol" do
      before { http.answer("^GSPC", status: 404, body: not_found) }

      it "escapes its caret in the path, as yfinance does" do
        expect { source.fetch(symbol: "^GSPC", since: nil) }.to raise_error(PriceSources::NoDataError)
        expect(http.requests.sole[:url]).to eq("https://query2.finance.yahoo.com/v8/finance/chart/%5EGSPC")
      end
    end

    context "with bars in the window" do
      before { http.answer("PG", status: 200, body: yahoo_body("pg_dividend")) }

      it "returns them as rows" do
        rows = travel_to(yahoo_now("pg_dividend")) { source.fetch(symbol: "PG", since: Date.new(2026, 10, 19)) }
        expect(rows.find { |row| row[:date] == Date.new(2026, 10, 23) })
          .to include(close: 161.02000427246094, dividends: 1.089, currency: "USD")
      end
    end

    context "with a symbol Yahoo doesn't know" do
      before { http.answer("NOPE", status: 404, body: not_found) }

      it "raises NoDataError with Yahoo's reason" do
        expect { source.fetch(symbol: "NOPE", since: nil) }
          .to raise_error(PriceSources::NoDataError, "NOPE: No data found, symbol may be delisted")
      end
    end

    context "with no bar in the window" do
      before { http.answer("AAPL", status: 200, body: yahoo_body("aapl_sunday")) }

      def fetch_sunday
        travel_to(yahoo_now("aapl_sunday")) { source.fetch(symbol: "AAPL", since: Date.new(2026, 11, 1)) }
      end

      context "while ^GSPC has bars" do
        before { http.answer("^GSPC", status: 200, body: yahoo_body("gspc_control")) }

        it "raises NoDataError, as Yahoo answers and has nothing for the symbol" do
          expect { fetch_sunday }
            .to raise_error(PriceSources::NoDataError, "AAPL: no finished bars since 2026-11-01, while ^GSPC has some")
        end

        it "checks ^GSPC over its last five days" do
          expect { fetch_sunday }.to raise_error(PriceSources::NoDataError)
          expect(http.requests.last).to include(symbol: "^GSPC", params: described_class::CONTROL_PARAMS)
        end
      end

      context "while ^GSPC has none either" do
        before { http.answer("^GSPC", status: 200, body: yahoo_body("aapl_sunday")) }

        it "raises FetchError, as Yahoo itself may be failing" do
          expect { fetch_sunday }
            .to raise_error(PriceSources::FetchError, "AAPL: no finished bars since 2026-11-01, and ^GSPC has none either")
        end
      end

      context "while ^GSPC fails" do
        before { http.answer("^GSPC", status: 503, body: "") }

        it "raises FetchError with ^GSPC's failure" do
          expect { fetch_sunday }.to raise_error(PriceSources::FetchError, /\^GSPC failed too: \^GSPC: Yahoo answered 503/)
        end
      end
    end

    context "with only the session still trading" do
      before do
        http.answer("BTC-USD", status: 200, body: yahoo_body("btc_live"))
        http.answer("^GSPC", status: 200, body: yahoo_body("gspc_control"))
      end

      it "raises NoDataError like a window without bars, as a retry seconds later finds the session still open" do
        expect { travel_to(yahoo_now("btc_live")) { source.fetch(symbol: "BTC-USD", since: Date.new(2026, 11, 7)) } }
          .to raise_error(PriceSources::NoDataError, "BTC-USD: no finished bars since 2026-11-07, while ^GSPC has some")
      end
    end

    [[429, "Too Many Requests"], [403, "Forbidden"], [503, "Service Unavailable"]].each do |status, body|
      context "with a #{status} answer" do
        before { http.answer("AAPL", status: status, body: body) }

        it "raises FetchError, which the sync retries" do
          expect { source.fetch(symbol: "AAPL", since: nil) }
            .to raise_error(PriceSources::FetchError, "AAPL: Yahoo answered #{status}")
        end
      end
    end

    context "with a 404 without Yahoo's no-data text" do
      before { http.answer("AAPL", status: 404, body: "<html>Not Found</html>") }

      it "raises FetchError rather than declaring the symbol dead" do
        expect { source.fetch(symbol: "AAPL", since: nil) }.to raise_error(PriceSources::FetchError, "AAPL: Yahoo answered 404")
      end
    end

    context "with an answer that isn't a chart" do
      before { http.answer("AAPL", status: 200, body: "<html>Will be right back</html>") }

      it "raises FetchError" do
        expect { source.fetch(symbol: "AAPL", since: nil) }.to raise_error(PriceSources::FetchError, /AAPL: unreadable answer/)
      end
    end

    context "with a chart that is a list" do
      before { http.answer("AAPL", status: 200, body: '{"chart":[]}') }

      it "raises FetchError" do
        expect { source.fetch(symbol: "AAPL", since: nil) }
          .to raise_error(PriceSources::FetchError, "AAPL: unreadable answer: no chart")
      end
    end

    context "with a 404 whose Yahoo reason isn't no data" do
      before do
        body = { chart: { result: nil, error: { code: "Not Found", description: "Service temporarily down" } } }
        http.answer("AAPL", status: 404, body: body.to_json)
      end

      it "raises FetchError rather than declaring the symbol dead" do
        expect { source.fetch(symbol: "AAPL", since: nil) }.to raise_error(PriceSources::FetchError, "AAPL: Yahoo answered 404")
      end
    end

    context "with a 404 whose chart is text" do
      before { http.answer("AAPL", status: 404, body: '{"chart":"Not Found"}') }

      it "raises FetchError" do
        expect { source.fetch(symbol: "AAPL", since: nil) }.to raise_error(PriceSources::FetchError, "AAPL: Yahoo answered 404")
      end
    end

    context "with indicators that are a list" do
      before do
        body = { chart: { result: [{ meta: { symbol: "AAPL" }, timestamp: [1_793_115_000], indicators: [] }] } }
        http.answer("AAPL", status: 200, body: body.to_json)
      end

      it "raises FetchError" do
        expect { source.fetch(symbol: "AAPL", since: nil) }.to raise_error(PriceSources::FetchError, /AAPL: unreadable chart/)
      end
    end

    context "with a request that never completes" do
      before { http.fail_with("AAPL", PriceSources::FetchError.new("https://query2.finance.yahoo.com: Timeout was reached")) }

      it "lets the transport's FetchError through" do
        expect { source.fetch(symbol: "AAPL", since: nil) }.to raise_error(PriceSources::FetchError, /Timeout was reached/)
      end
    end
  end

  describe "the contract with AssetSyncJob" do
    it "keeps the job's concurrency guard longer than a sync's two fetches, each with its ^GSPC check" do
      expect(AssetSyncJob::CONCURRENCY_DURATION).to be > (4 * PriceSources::ImpersonatedHttpService::TIMEOUT).seconds
    end
  end

  describe "#name_for" do
    it "names Yahoo for every symbol, as sync attempts record it" do
      expect(source.name_for("AAPL")).to eq("yahoo")
    end
  end
end
