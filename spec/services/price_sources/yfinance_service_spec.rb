# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YfinanceService do
  subject(:source) { described_class.new(python: "sh", script: file_fixture("fake_asset_data.sh")) }

  let(:row) do
    { date: Date.new(2024, 1, 2), open: 100.0, high: 110.0, low: 90.0, close: 105.0, volume: 1000,
      dividends: 0.5, stock_splits: 2.0 }
  end

  def leftover_csvs
    Rails.root.glob("tmp/*_prices.csv")
  end

  def commands_run
    commands = []
    allow(PriceSources::PythonScriptRunnerService).to receive(:call).and_wrap_original do |original, **args|
      commands << args
      original.call(**args)
    end
    commands
  end

  describe "#fetch" do
    context "without a since date" do
      it "returns the script's rows, parsed" do
        expect(source.fetch(symbol: "AAPL", since: nil)).to eq([row])
      end

      it "allows the full-history timeout" do
        commands = commands_run
        source.fetch(symbol: "AAPL", since: nil)
        expect(commands.sole[:timeout]).to eq(described_class::FULL_HISTORY_TIMEOUT)
      end
    end

    context "with a since date" do
      it "passes it to the script" do
        rows = source.fetch(symbol: "AAPL", since: Date.new(2026, 3, 4))
        expect(rows.sole[:date]).to eq(Date.new(2026, 3, 4))
      end

      it "allows only the shorter timeout" do
        commands = commands_run
        source.fetch(symbol: "AAPL", since: Date.new(2026, 3, 4))
        expect(commands.sole[:timeout]).to eq(described_class::INCREMENTAL_TIMEOUT)
      end
    end

    it "reads the currency the script says the rows are quoted in" do
      expect(source.fetch(symbol: "QUOTED", since: nil).sole[:currency]).to eq("USD")
    end

    it "gives symbols differing only by punctuation prefix different temp files" do
      commands = commands_run
      source.fetch(symbol: "^GSPC", since: nil)
      source.fetch(symbol: "GSPC", since: nil)
      expect(commands.map { |run| run[:command][3] }.uniq.size).to eq(2)
    end

    it "writes its temp file under tmp/" do
      commands = commands_run
      source.fetch(symbol: "^GSPC", since: nil)
      expect(commands.sole[:command]).to include(Rails.root.join("tmp/_gspc_prices.csv"))
    end

    it "removes its temp file" do
      source.fetch(symbol: "AAPL", since: nil)
      expect(leftover_csvs).to be_empty
    end

    context "with a symbol the script says has no data" do
      it "raises NoDataError with the script's reason alone, for a full fetch" do
        expect { source.fetch(symbol: "NOPE", since: nil) }
          .to raise_error(PriceSources::NoDataError, "No data found for symbol: NOPE")
      end

      it "raises NoDataError with the script's reason alone, for an incremental fetch" do
        expect { source.fetch(symbol: "NOPE", since: Date.new(2026, 3, 4)) }
          .to raise_error(PriceSources::NoDataError, "No data found for symbol: NOPE")
      end
    end

    context "with a script that fails" do
      it "raises FetchError with its reason, for a full fetch" do
        expect { source.fetch(symbol: "DOWN", since: nil) }.to raise_error(PriceSources::FetchError, /Failed to connect/)
      end

      it "raises FetchError with its reason, for an incremental fetch" do
        expect { source.fetch(symbol: "DOWN", since: Date.new(2026, 3, 4)) }
          .to raise_error(PriceSources::FetchError, /Failed to connect/)
      end
    end

    context "with a script that outlives its timeout" do
      before { stub_const("#{described_class}::INCREMENTAL_TIMEOUT", 0.1) }

      it "raises FetchError" do
        expect { source.fetch(symbol: "SLOW", since: Date.new(2026, 3, 4)) }
          .to raise_error(PriceSources::FetchError, /Timeout/)
      end
    end

    context "with a file whose columns have changed" do
      it "raises FetchError and removes the file" do
        expect { source.fetch(symbol: "RENAMED", since: nil) }
          .to raise_error(PriceSources::FetchError, /Missing required columns/)
        expect(leftover_csvs).to be_empty
      end
    end

    context "with a malformed file" do
      it "raises FetchError" do
        expect { source.fetch(symbol: "BROKEN", since: nil) }.to raise_error(PriceSources::FetchError)
      end
    end

    context "with a script that succeeds without writing a file" do
      it "raises FetchError instead of reporting an empty result" do
        expect { source.fetch(symbol: "NOFILE", since: nil) }
          .to raise_error(PriceSources::FetchError, /no file/)
      end
    end
  end

  describe "the contract with asset_data.py" do
    let(:script) { Rails.root.join("asset_data.py").read }

    it "agrees on the flag for a since date" do
      expect(script).to include('"--since"')
    end

    it "keeps the job's concurrency guard longer than a full fetch" do
      expect(AssetSyncJob::CONCURRENCY_DURATION).to be > described_class::FULL_HISTORY_TIMEOUT.seconds
    end
  end

  describe "#name_for" do
    it "names yfinance for every symbol, as sync attempts record it" do
      expect(source.name_for("AAPL")).to eq("yfinance")
    end
  end
end
