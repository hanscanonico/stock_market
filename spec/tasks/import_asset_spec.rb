# frozen_string_literal: true

require "rails_helper"
require "rake"
require "csv"

RSpec.describe "data:import_asset" do
  describe "Rake Task Loading" do
    describe "data:import_asset task" do
      it "can be loaded and accessed" do
        task = Rake::Task["data:import_asset"]
        expect(task).to be_a(Rake::Task)
        expect(task.name).to eq("data:import_asset")
      end
    end
  end

  describe "DRY_RUN functionality" do
    describe "DRY_RUN parameter parsing" do
      it "correctly parses DRY_RUN=true" do
        ENV["DRY_RUN"] = "true"
        dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"
        expect(dry_run).to be true
        ENV.delete("DRY_RUN")
      end

      it "correctly parses DRY_RUN=false" do
        ENV["DRY_RUN"] = "false"
        dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"
        expect(dry_run).to be false
        ENV.delete("DRY_RUN")
      end

      context "when DRY_RUN not set" do
        it "defaults to false" do
          ENV.delete("DRY_RUN")
          dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"
          expect(dry_run).to be false
        end
      end

      it "handles case insensitive DRY_RUN values" do
        ENV["DRY_RUN"] = "TRUE"
        dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"
        expect(dry_run).to be true

        ENV["DRY_RUN"] = "True"
        dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"
        expect(dry_run).to be true

        ENV.delete("DRY_RUN")
      end
    end

    describe "DRY_RUN prevents data import" do
      before do
        Asset.find_by_symbol("TEST")&.destroy
        ENV.delete("DRY_RUN")
        ENV.delete("SYMBOL")
        ENV.delete("NAME")
        ENV.delete("CSV_FILE")
      end

      after do
        ENV.delete("DRY_RUN")
        ENV.delete("SYMBOL")
        ENV.delete("NAME")
        ENV.delete("CSV_FILE")
      end

      context "when DRY_RUN=true with direct symbol" do
        it "does not import data" do
          initial_count = Asset.count

          ENV["DRY_RUN"] = "true"
          ENV["SYMBOL"] = "TEST"
          ENV["NAME"] = "Test Company"

          # A dry run aborts via `exit` before touching the DB.
          expect do
            Rake::Task["data:import_asset"].invoke
          end.to raise_error(SystemExit)

          Rake::Task["data:import_asset"].reenable

          expect(Asset.count).to eq(initial_count)
          expect(Asset.find_by_symbol("TEST")).to be_nil
        end
      end

      context "when DRY_RUN=true with CSV file" do
        it "does not import data" do
          initial_count = Asset.count

          test_csv = Rails.root.join("test_dry_run.csv")
          CSV.open(test_csv, "w") do |csv|
            csv << ["Date", "Open", "High", "Low", "Close", "Volume", "Dividends", "Stock Splits"]
            csv << %w[2024-01-01 100 110 95 105 1000 0 0]
          end

          ENV["DRY_RUN"] = "true"
          ENV["CSV_FILE"] = "test_dry_run.csv"
          ENV["SYMBOL"] = "TEST"
          ENV["NAME"] = "Test Company"

          # A dry run aborts via `exit` before touching the DB.
          expect do
            Rake::Task["data:import_asset"].invoke
          end.to raise_error(SystemExit)

          Rake::Task["data:import_asset"].reenable

          FileUtils.rm_f(test_csv)

          expect(Asset.count).to eq(initial_count)
          expect(Asset.find_by_symbol("TEST")).to be_nil
        end
      end

      context "when DRY_RUN=false (normal mode)" do
        it "imports data" do
          initial_count = Asset.count

          test_csv = Rails.root.join("test_normal_import.csv")
          CSV.open(test_csv, "w") do |csv|
            csv << ["Date", "Open", "High", "Low", "Close", "Volume", "Dividends", "Stock Splits"]
            csv << %w[2024-01-01 100 110 95 105 1000 0 0]
          end

          ENV["DRY_RUN"] = "false"
          ENV["CSV_FILE"] = "test_normal_import.csv"
          ENV["SYMBOL"] = "TEST"
          ENV["NAME"] = "Test Company"

          Rake::Task["data:import_asset"].invoke

          Rake::Task["data:import_asset"].reenable

          FileUtils.rm_f(test_csv)

          expect(Asset.count).to eq(initial_count + 1)
          expect(Asset.find_by_symbol("TEST")).to be_present
        end
      end
    end
  end

  describe "data:import_asset sync outcome" do
    let(:symbol) { "STO18" }
    let(:asset) { Asset.find_by_symbol(symbol) }
    let(:attempt) { AssetSyncAttempt.find_by!(symbol: symbol) }

    before do
      ENV["SYMBOL"] = symbol
      ENV["NAME"] = "Outcome Test"
      Rake::Task["data:import_asset"].reenable
    end

    # Rake re-raises a stored SystemExit on the next invoke until reenabled, which aborts RSpec silently.
    after do
      Rake::Task["data:import_asset"].reenable
      ENV.delete("SYMBOL")
      ENV.delete("NAME")
    end

    def run_import
      Rake::Task["data:import_asset"].invoke
    end

    def data_updated_events
      OutboxEvent.unprocessed.where(event_type: OutboxEvent::ASSET_DATA_UPDATED, aggregate_id: asset.id)
    end

    def expect_recorded_success
      expect(attempt).to be_status_succeeded
      expect(attempt.asset).to eq(asset)
      expect(asset.last_synced_at).to be_within(1.minute).of(Time.current)
      expect(data_updated_events.count).to eq(1)
    end

    def expect_recorded_failure(error_class, message)
      expect { run_import }.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(1) }

      expect(attempt).to be_status_failed
      expect(attempt.error_class).to eq(error_class)
      expect(attempt.error_message).to include(message)
      expect(attempt.category).to eq(Asset.determine_category(symbol))
    end

    describe "sync path" do
      context "with a successful sync" do
        before { price_source.add_rows(symbol, [price_row(Date.new(2024, 1, 2))]) }

        it "records a succeeded attempt, stamps last_synced_at and emits one data-updated event" do
          run_import

          expect_recorded_success
        end
      end

      context "with a failing sync" do
        before { price_source.fail_with(symbol, PriceSources::FetchError.new("yahoo is down")) }

        it "records a failed attempt with its error and exits 1" do
          expect_recorded_failure("PriceSources::FetchError", "yahoo is down")
        end
      end
    end

    describe "CSV path" do
      let(:csv_dir) { Dir.mktmpdir }
      let(:csv_path) { File.join(csv_dir, "outcome.csv") }

      before { ENV["CSV_FILE"] = csv_path }

      after do
        ENV.delete("CSV_FILE")
        FileUtils.rm_rf(csv_dir)
      end

      context "with a valid file" do
        before do
          CSV.open(csv_path, "w") do |csv|
            csv << %w[Date Open High Low Close Volume]
            csv << %w[2024-01-02 100 110 95 105 1000]
          end
        end

        it "records a succeeded attempt, stamps last_synced_at and emits one data-updated event" do
          run_import

          expect_recorded_success
        end

        it "names the file as the attempt's price source" do
          run_import

          expect(attempt.price_source).to eq("csv")
        end
      end

      context "with rows that are all already imported" do
        before do
          CSV.open(csv_path, "w") do |csv|
            csv << %w[Date Open High Low Close Volume]
            csv << %w[2024-01-02 100 110 95 105 1000]
          end
          run_import
          AssetSyncAttempt.delete_all
          OutboxEvent.delete_all
          Rake::Task["data:import_asset"].reenable
        end

        it "still counts as a success" do
          run_import

          expect_recorded_success
        end
      end

      context "with a file missing required columns" do
        before { CSV.open(csv_path, "w") { |csv| csv << %w[Date Open] } }

        it "records a failed attempt with its error and exits 1" do
          expect_recorded_failure("ArgumentError", "Missing required columns")
        end
      end

      context "with a file that does not exist" do
        it "records a failed attempt with its error and exits 1" do
          expect_recorded_failure("ArgumentError", "File not found")
        end
      end

      context "with a file holding no usable rows" do
        before do
          CSV.open(csv_path, "w") do |csv|
            csv << %w[Date Open High Low Close Volume]
            csv << %w[not-a-date 100 110 95 105 1000]
          end
        end

        it "records a failed attempt, rolls the new asset back and emits no event" do
          expect_recorded_failure("PriceSources::NoDataError", "no usable rows among 1")

          expect(asset).to be_nil
          expect(OutboxEvent.where(event_type: OutboxEvent::ASSET_DATA_UPDATED)).to be_empty
        end
      end
    end
  end

  describe "Import Company Logic" do
    describe "Stock symbol detection" do
      it "maps known company names to their symbol" do
        expect(find_stock_symbol("Apple Inc.")).to eq("AAPL")
        expect(find_stock_symbol("Capgemini")).to eq("CAP.PA")
      end
    end

    describe "Index determination" do
      it "determines correct index based on symbol" do
        index_rules = {
          /^[A-Z]{1,4}$/ => "NASDAQ",
          /^[A-Z]{1,4}\.PA$/ => "Euronext Paris",
          /^[A-Z]{1,4}\.L$/ => "London Stock Exchange"
        }

        expect("AAPL".match?(index_rules.keys[0])).to be true
        expect("CAP.PA".match?(index_rules.keys[1])).to be true
      end
    end
  end
end
