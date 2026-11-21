# frozen_string_literal: true

module PriceSources
  # Records only the cases with no fixture yet: re-recorded answers move adjusted prices, so delete a fixture to
  # replace it, then check the specs' expected values again (ADR 0010).
  class YahooFixtureRecorderService
    include Callable

    DIRECTORY = Rails.root.join("spec/fixtures/files/yahoo_chart")
    MANIFEST = "recordings.yml"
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
      "dead_symbol" => { symbol: "MATIC-USD", since: "2026-10-26", through: "2026-11-06" },
      # The window yfinance asked for, opening at midnight in the exchange's zone, against the adapter's day-early one.
      "ctva_split_yfinance_window" => { symbol: "CTVA", since: "2026-09-24", through: "2026-10-08",
                                        opens_in: "America/New_York" },
      "ai_paris_yfinance_window" => { symbol: "AI.PA", since: "2026-10-26", through: "2026-11-06",
                                      opens_in: "Europe/Paris" },
      "eurusd_dst_yfinance_window" => { symbol: "EURUSD=X", since: "2026-10-19", through: "2026-10-30",
                                        opens_in: "Europe/London" }
    }.freeze

    def initialize(http: ImpersonatedHttpService.new, directory: DIRECTORY, cases: CASES, pause: PAUSE)
      @http = http
      @directory = Pathname(directory)
      @cases = cases
      @pause = pause
    end

    def call
      FileUtils.mkdir_p(@directory)
      kept = manifest.select { |name, _recording| @cases.key?(name) && @directory.join("#{name}.json").exist? }
      recorded = @cases.except(*kept.keys).to_h { |name, request| [name, record(name, **request)] }
      @directory.join(MANIFEST).write(@cases.keys.index_with { |name| kept[name] || recorded[name] }.to_yaml)
      recorded
    end

    private

    def manifest
      path = @directory.join(MANIFEST)
      path.exist? ? YAML.safe_load(path.read) : {}
    end

    def record(name, symbol:, since: nil, through: nil, opens_in: nil, control: false)
      now = Time.current
      params = control ? YahooService::CONTROL_PARAMS : window(since, through, opens_in, now)
      response = @http.get(YahooService.chart_url(symbol), params: params)
      @directory.join("#{name}.json").write(response.body)
      sleep(@pause)
      { "symbol" => symbol, "since" => since, "params" => params.stringify_keys, "status" => response.status,
        "recorded_at" => now.utc.iso8601 }
    end

    def window(since, through, opens_in, now)
      window_end = through ? Date.parse(through).next_day.to_time(:utc) : now
      params = YahooService.chart_params(since: Date.parse(since), now: window_end)
      opens_in ? params.merge(period1: Date.parse(since).in_time_zone(opens_in).to_i) : params
    end
  end
end
