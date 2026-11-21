# frozen_string_literal: true

require "open3"

module PriceSources
  # bin/rails yahoo:compare (STO-99). Yahoo's adjusted closes jitter between requests, so exact parity is checked on
  # the adapter's own answer replayed through yfinance, and the live pair may only drift that much (ADR 0010).
  class YahooComparisonService
    include Callable

    class AnswerRecorder
      def initialize(http)
        @http = http
        @answers = {}
      end

      def get(url, params:)
        @http.get(url, params: params).tap { |response| @answers[url] = { params: params, response: response } }
      end

      def answer_for(symbol)
        @answers[YahooService.chart_url(symbol)]
      end
    end

    DIRECTORY = Rails.root.join("tmp/yahoo_comparison")
    PYTHON = Rails.root.join("venv/bin/python")
    REPLAY_SCRIPT = Rails.root.join("asset_data_replay.py")
    PAUSE = 3
    # config/recurring.yml imports from 03:00 to about 05:31 UTC and catches up at 10:30, from the same home IP.
    IMPORT_WINDOWS = [((2.hours + 45.minutes).to_i...(5.hours + 45.minutes).to_i),
                      ((10.hours + 15.minutes).to_i...11.hours.to_i)].freeze
    PRICE_FIELDS = Assets::SyncService::PRICE_FIELDS
    FIELDS = Assets::SyncService::NUMERIC_FIELDS
    EXACT_FIELDS = (FIELDS - PRICE_FIELDS).freeze
    SCALE = Assets::SyncService::PRICE_SCALE
    # Relative. Yahoo's request-to-request jitter measured up to a few parts per million (2026-11-07).
    DRIFT_LIMIT = 1e-5

    def self.configured_symbols
      Asset.all_defined_symbols.pluck(:symbol).uniq
    end

    def self.yfinance_replay(body:, symbol:, now:)
      Dir.mktmpdir do |dir|
        answer = File.join(dir, "answer.json")
        rows = File.join(dir, "rows.csv")
        File.write(answer, body)
        output, = Open3.capture2(PYTHON.to_s, "-I", REPLAY_SCRIPT.to_s, answer, symbol, rows, "--now", now.to_i.to_s)
        outcome = output.lines.last.to_s.strip
        outcome == "ROWS" ? { outcome: outcome, rows: CsvRowsService.call(rows) } : { outcome: outcome }
      end
    end

    def initialize(symbols: self.class.configured_symbols, python: YfinanceService.new,
                   http: ImpersonatedHttpService.new, replay: self.class.method(:yfinance_replay),
                   directory: DIRECTORY, pause: PAUSE)
      @symbols = symbols
      @python = python
      @http = http
      @replay = replay
      @directory = Pathname(directory)
      @pause = pause
    end

    def call
      FileUtils.mkdir_p(@directory)
      results = previous_results
      @stopped = false
      pending(results).each do |symbol|
        @stopped = during_import?
        break if @stopped

        results[symbol] = compare(symbol)
        results_file.open("a") { |file| file.puts(results[symbol].to_json) }
        sleep(@pause)
      end
      write_report(results)
      summary(results)
    end

    private

    def during_import?
      now = Time.current.utc.seconds_since_midnight
      IMPORT_WINDOWS.any? { |window| window.cover?(now) }
    end

    def results_file
      @directory.join("results.jsonl")
    end

    def previous_results
      return {} unless results_file.exist?

      results_file.readlines.to_h { |line| JSON.parse(line).then { |result| [result["symbol"], result] } }
    end

    def pending(results)
      @symbols.reject { |symbol| results[symbol] && results[symbol]["verdict"] != "retry" }
    end

    def compare(symbol)
      recorder = AnswerRecorder.new(@http)
      ruby = outcome { YahooService.new(http: recorder).fetch(symbol: symbol, since: nil) }
      replay = replay_check(symbol, recorder.answer_for(symbol))
      python = outcome { @python.fetch(symbol: symbol, since: nil) }
      result = { "symbol" => symbol, "compared_at" => Time.current.utc.iso8601, "replay" => replay }
      result.merge!(sides(python, ruby))
      result.merge!(live_differences(stored(python[:rows]), stored(ruby[:rows]))) if python[:rows] && ruby[:rows]
      result.merge("verdict" => verdict(result))
    end

    def sides(python, ruby)
      { "python" => python[:outcome], "ruby" => ruby[:outcome],
        "python_rows" => python[:rows]&.size, "ruby_rows" => ruby[:rows]&.size,
        "python_message" => python[:message], "ruby_message" => ruby[:message] }.compact
    end

    def outcome
      { outcome: "rows", rows: yield }
    rescue StandardError => e
      { outcome: e.class.name.demodulize, message: e.message.truncate(500) }
    end

    # The same answer through both: identical rows, or the same reason for having none.
    def replay_check(symbol, answer)
      return "none" unless answer && answer[:response].status == 200

      now = Time.zone.at(answer[:params][:period2])
      expected = @replay.call(body: answer[:response].body, symbol: symbol, now: now)
      actual = ruby_replay(answer[:response].body, now)
      return "#{expected[:outcome]} vs #{actual[:outcome]}" unless expected[:outcome] == actual[:outcome]

      mismatch = first_mismatch(expected[:rows], actual[:rows]) if expected[:outcome] == "ROWS"
      mismatch ? "mismatch: #{mismatch}" : "identical"
    end

    def ruby_replay(body, now)
      rows = YahooChartRowsService.call(JSON.parse(body, allow_nan: true).dig("chart", "result", 0), now: now)
      rows.empty? ? { outcome: "NO_BARS" } : { outcome: "ROWS", rows: rows }
    rescue FetchError => e
      { outcome: e.message.end_with?(YahooChartRowsService::UNFINISHED_SESSION) ? "UNFINISHED" : "ERROR #{e.message}" }
    end

    def first_mismatch(python_rows, ruby_rows)
      return "#{python_rows.size} rows vs #{ruby_rows.size}" unless python_rows.size == ruby_rows.size

      python_rows.zip(ruby_rows).each do |python_row, ruby_row|
        field = [:date, *FIELDS, :currency].find { |key| python_row[key] != ruby_row[key] }
        return "#{python_row[:date]} #{field} #{python_row[field].inspect} vs #{ruby_row[field].inspect}" if field
      end
      nil
    end

    # The rows Assets::SyncService would write: priced, the first of a date. Values stay raw until compared.
    def stored(rows)
      return unless rows

      priced = rows.reject { |row| PRICE_FIELDS.all? { |field| row[field].nil? } }.uniq { |row| row[:date] }
      priced.to_h { |row| [row[:date], row.slice(*FIELDS, :currency)] }
    end

    def live_differences(python_rows, ruby_rows)
      pairs = (python_rows.keys & ruby_rows.keys).sort.map { |date| [python_rows[date], ruby_rows[date]] }
      { "missing" => (python_rows.keys - ruby_rows.keys).sort.map(&:iso8601),
        "extra" => (ruby_rows.keys - python_rows.keys).sort.map(&:iso8601),
        "python_currency" => python_rows.values.last&.dig(:currency),
        "ruby_currency" => ruby_rows.values.last&.dig(:currency) }.merge(value_differences(pairs))
    end

    def value_differences(pairs)
      { "max_difference" => FIELDS.to_h { |field| [field.to_s, max_difference(pairs, field)] },
        "drifted_rows" => pairs.count { |pair| drifted?(pair) },
        "max_drift" => PRICE_FIELDS.filter_map { |field| max_drift(pairs, field) }.max || 0.0,
        "nil_mismatches" => nil_mismatches(pairs) }
    end

    def drifted?(pair)
      PRICE_FIELDS.any? { |field| scaled_difference(pair, field).to_f.positive? }
    end

    def scaled_difference((python_row, ruby_row), field)
      return unless python_row[field] && ruby_row[field]

      (python_row[field].round(SCALE) - ruby_row[field].round(SCALE)).abs.round(SCALE)
    end

    def max_difference(pairs, field)
      pairs.filter_map { |pair| scaled_difference(pair, field) }.max || 0
    end

    def max_drift(pairs, field)
      pairs.filter_map do |python_row, ruby_row|
        python_value = python_row[field]
        ruby_value = ruby_row[field]
        next unless python_value && ruby_value && (python_value.nonzero? || ruby_value.nonzero?)

        (python_value - ruby_value).abs / [python_value.abs, ruby_value.abs].max
      end.max
    end

    def nil_mismatches(pairs)
      counts = FIELDS.to_h do |field|
        [field.to_s, pairs.count { |python_row, ruby_row| python_row[field].nil? != ruby_row[field].nil? }]
      end
      counts.select { |_field, count| count.positive? }
    end

    def verdict(result)
      outcomes = result.values_at("python", "ruby")
      return "retry" if outcomes.include?("FetchError")
      return "different" unless %w[identical none].include?(result["replay"])
      return outcomes.uniq.one? ? "clean" : "different" unless outcomes == %w[rows rows]

      alike?(result) ? "clean" : "different"
    end

    def alike?(result)
      result["missing"].empty? && result["extra"].empty? && result["nil_mismatches"].empty? &&
        EXACT_FIELDS.all? { |field| result["max_difference"][field.to_s].zero? } &&
        result["max_drift"] <= DRIFT_LIMIT && result["python_currency"] == result["ruby_currency"]
    end

    def summary(results)
      verdicts = @symbols.map { |symbol| results.dig(symbol, "verdict") || "pending" }.tally
      counts = %w[clean different retry pending].map { |verdict| "#{verdicts[verdict] || 0} #{verdict}" }.join(", ")
      stop = "Stopped for the nightly import; rerun after 05:45 UTC to resume." if @stopped
      { text: ["#{@symbols.size} configured symbols: #{counts}.", stop].compact.join(" "),
        report: @directory.join("report.md"), stopped: @stopped }
    end

    def write_report(results)
      YahooComparisonReportService.call(results: @symbols.filter_map { |symbol| results[symbol] },
                                        summary: summary(results)[:text], directory: @directory)
    end
  end
end
