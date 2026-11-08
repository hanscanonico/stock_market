# frozen_string_literal: true

require "csv"

module PriceSources
  # Owns the contract with asset_data.py: argv, exit codes (through the runner) and the private temp CSV.
  class YfinanceService
    FULL_HISTORY_TIMEOUT = 300
    INCREMENTAL_TIMEOUT = 120

    def initialize(python: Rails.root.join("venv/bin/python"), script: Rails.root.join("asset_data.py"))
      @python = python
      @script = script
    end

    def name_for(_symbol)
      "yfinance"
    end

    def fetch(symbol:, since:)
      output = output_path(symbol)
      run_script(symbol, output, since)
      raise FetchError, "#{symbol}: asset_data.py exited 0 but wrote no file" unless File.exist?(output)

      CsvRowsService.call(output)
    rescue ArgumentError, CSV::MalformedCSVError => e
      raise FetchError, "#{symbol}: unreadable output from asset_data.py: #{e.message}"
    ensure
      FileUtils.rm_f(output)
    end

    private

    def run_script(symbol, output, since)
      PythonScriptRunnerService.call(
        timeout: since ? INCREMENTAL_TIMEOUT : FULL_HISTORY_TIMEOUT,
        command: [@python, @script, symbol, output, *(["--since", since.iso8601] if since)]
      )
    end

    def output_path(symbol)
      Rails.root.join("tmp/#{symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_prices.csv")
    end
  end
end
