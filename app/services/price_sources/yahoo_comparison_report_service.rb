# frozen_string_literal: true

require "csv"

module PriceSources
  # The comparison's report.md, listing every symbol that isn't clean, and report.csv, one line per symbol.
  class YahooComparisonReportService
    include Callable

    COLUMNS = %w[symbol verdict replay python ruby python_rows ruby_rows missing extra drifted_rows max_drift
                 volume dividends stock_splits python_currency ruby_currency python_message ruby_message].freeze
    EXACT_FIELDS = YahooComparisonService::EXACT_FIELDS

    def initialize(results:, summary:, directory:)
      @results = results
      @summary = summary
      @directory = Pathname(directory)
    end

    def call
      @directory.join("report.md").write(markdown)
      CSV.open(@directory.join("report.csv"), "w") do |csv|
        csv << COLUMNS
        @results.each { |result| csv << csv_line(result) }
      end
    end

    private

    def csv_line(result)
      differences = result["max_difference"] || {}
      [*result.values_at("symbol", "verdict", "replay", "python", "ruby", "python_rows", "ruby_rows"),
       result["missing"]&.size, result["extra"]&.size, result["drifted_rows"], result["max_drift"],
       *EXACT_FIELDS.map { |field| differences[field.to_s] },
       *result.values_at("python_currency", "ruby_currency", "python_message", "ruby_message")]
    end

    def markdown
      lines = ["# Yahoo adapter comparison", "", @summary, "",
               "| Symbol | Verdict | Replay | yfinance | Ruby | Rows | Missing | Extra | Details | Currency |",
               "|---|---|---|---|---|---|---|---|---|---|"]
      @results.reject { |result| result["verdict"] == "clean" }.each { |result| lines << markdown_line(result) }
      lines.join("\n") << "\n"
    end

    def markdown_line(result)
      cells = [*result.values_at("symbol", "verdict", "replay", "python", "ruby"),
               "#{result['python_rows']}/#{result['ruby_rows']}",
               result["missing"]&.first(5)&.join(" "), result["extra"]&.first(5)&.join(" "), details(result),
               "#{result['python_currency']}/#{result['ruby_currency']}"]
      "| #{cells.join(' | ')} |"
    end

    def details(result)
      exact = (result["max_difference"] || {}).slice(*EXACT_FIELDS.map(&:to_s)).reject { |_field, value| value.zero? }
      drift = "drift #{result['max_drift']}" if result["max_drift"].to_f > YahooComparisonService::DRIFT_LIMIT
      [*exact.map { |field, value| "#{field} #{value}" }, drift, *result.values_at("python_message", "ruby_message")]
        .compact.join("; ")
    end
  end
end
