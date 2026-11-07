# frozen_string_literal: true

module PriceSources
  # Records Yahoo's answers to the adapter's own requests as the specs' fixtures (bin/rails yahoo:record_fixtures).
  # Re-recording moves adjusted prices, so the specs' expected values need checking again (ADR 0010).
  class YahooFixtureRecorderService
    include Callable

    DIRECTORY = Rails.root.join("spec/fixtures/files/yahoo_chart")
    PAUSE = 2
    CASES = {
      "aapl" => { symbol: "AAPL", since: "2026-10-26", through: "2026-11-06" },
      "pg_dividend" => { symbol: "PG", since: "2026-10-19", through: "2026-10-30" },
      "spy_dividend" => { symbol: "SPY", since: "2026-09-14", through: "2026-09-25" },
      "ctva_split" => { symbol: "CTVA", since: "2026-09-24", through: "2026-10-08" },
      "eqqq_pence" => { symbol: "EQQQ.L", since: "2026-09-07", through: "2026-09-18" },
      "ct_cents" => { symbol: "CT=F", since: "2026-10-26", through: "2026-11-06" },
      "ai_paris" => { symbol: "AI.PA", since: "2026-10-26", through: "2026-11-06" },
      "eurusd_dst" => { symbol: "EURUSD=X", since: "2026-10-19", through: "2026-10-30" },
      "gc_future" => { symbol: "GC=F", since: "2026-10-26", through: "2026-11-06" },
      "gspc" => { symbol: "^GSPC", since: "2026-10-26", through: "2026-11-06" },
      "tnx" => { symbol: "^TNX", since: "2026-10-26", through: "2026-11-06" },
      "btc_live" => { symbol: "BTC-USD", since: "2026-11-03" },
      "gspc_control" => { symbol: "^GSPC", control: true },
      "aapl_weekend" => { symbol: "AAPL", since: "2026-10-31", through: "2026-11-01" },
      "aapl_sunday" => { symbol: "AAPL", since: "2026-11-01", through: "2026-11-01" },
      "dead_symbol" => { symbol: "MATIC-USD", since: "2026-10-26", through: "2026-11-06" }
    }.freeze

    def initialize(http: ImpersonatedHttpService.new, directory: DIRECTORY, cases: CASES, pause: PAUSE)
      @http = http
      @directory = Pathname(directory)
      @cases = cases
      @pause = pause
    end

    def call
      FileUtils.mkdir_p(@directory)
      recordings = @cases.to_h { |name, request| [name, record(name, **request)] }
      @directory.join("recordings.yml").write(recordings.to_yaml)
      recordings
    end

    private

    def record(name, symbol:, since: nil, through: nil, control: false)
      now = Time.current
      params = control ? YahooService::CONTROL_PARAMS : window(since, through, now)
      response = @http.get(YahooService.chart_url(symbol), params: params)
      @directory.join("#{name}.json").write(response.body)
      sleep(@pause)
      { "symbol" => symbol, "since" => since, "params" => params.stringify_keys, "status" => response.status,
        "recorded_at" => now.utc.iso8601 }
    end

    def window(since, through, now)
      window_end = through ? Date.parse(through).next_day.to_time(:utc) : now
      YahooService.chart_params(since: Date.parse(since), now: window_end)
    end
  end
end
