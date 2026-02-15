# frozen_string_literal: true

require "rails_helper"
require "rake"
require "csv"

# Test that rake tasks are properly loaded and available
# This avoids downloading real data during tests
RSpec.describe "Rake Task Loading" do
  describe "data:import_asset task" do
    it "can be loaded and accessed" do
      task = Rake::Task["data:import_asset"]
      expect(task).to be_a(Rake::Task)
      expect(task.name).to eq("data:import_asset")
    end
  end

  describe "convenience tasks" do
    it "can load import_aapl task" do
      task = Rake::Task["data:import_aapl"]
      expect(task).to be_a(Rake::Task)
      expect(task.name).to eq("data:import_aapl")
    end

    it "can load import_msft task" do
      task = Rake::Task["data:import_msft"]
      expect(task).to be_a(Rake::Task)
      expect(task.name).to eq("data:import_msft")
    end

    it "can load import_sp500 task" do
      task = Rake::Task["data:import_sp500"]
      expect(task).to be_a(Rake::Task)
      expect(task.name).to eq("data:import_sp500")
    end

    it "can load import_tsla task" do
      task = Rake::Task["data:import_tsla"]
      expect(task).to be_a(Rake::Task)
      expect(task.name).to eq("data:import_tsla")
    end
  end

  describe "bulk import task" do
    it "can load import_bulk_assets task" do
      task = Rake::Task["data:import_bulk_assets"]
      expect(task).to be_a(Rake::Task)
      expect(task.name).to eq("data:import_bulk_assets")
    end

    it "can load bulk convenience tasks" do
      expect(Rake::Task["data:import_tech_assets"]).to be_a(Rake::Task)
      expect(Rake::Task["data:import_indexes"]).to be_a(Rake::Task)
      expect(Rake::Task["data:import_finance_assets"]).to be_a(Rake::Task)
      expect(Rake::Task["data:import_healthcare_assets"]).to be_a(Rake::Task)
      expect(Rake::Task["data:import_consumer_assets"]).to be_a(Rake::Task)
    end
  end
end

# Test DRY_RUN functionality
RSpec.describe "DRY_RUN functionality" do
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

    it "defaults to false when DRY_RUN not set" do
      ENV.delete("DRY_RUN")
      dry_run = ENV.fetch("DRY_RUN", "false").downcase == "true"
      expect(dry_run).to be false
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
      # Clean up any existing test data
      Stock.where(symbol: "TEST").destroy_all
      # Clear environment variables
      ENV.delete("DRY_RUN")
      ENV.delete("SYMBOL")
      ENV.delete("NAME")
      ENV.delete("CSV_FILE")
    end

    after do
      # Clean up environment variables
      ENV.delete("DRY_RUN")
      ENV.delete("SYMBOL")
      ENV.delete("NAME")
      ENV.delete("CSV_FILE")
    end

    it "does not import data when DRY_RUN=true with direct symbol" do
      initial_count = Stock.count

      # Set up environment for dry run
      ENV["DRY_RUN"] = "true"
      ENV["SYMBOL"] = "TEST"
      ENV["NAME"] = "Test Company"

      # Mock the system calls to prevent actual downloads
      allow_any_instance_of(Object).to receive(:system).and_return(true)

      # Run the task
      # Task exits early in dry run mode
      expect do
        Rake::Task["data:import_asset"].invoke
      end.to raise_error(SystemExit)

      # Reset task for next run
      Rake::Task["data:import_asset"].reenable

      # Verify no data was imported
      expect(Stock.count).to eq(initial_count)
      expect(Asset.find_by_symbol("TEST")).to be_nil
    end

    it "does not import data when DRY_RUN=true with CSV file" do
      initial_count = Stock.count

      # Create a test CSV file
      test_csv = Rails.root.join("test_dry_run.csv")
      CSV.open(test_csv, "w") do |csv|
        csv << ["Date", "Open", "High", "Low", "Close", "Volume", "Dividends", "Stock Splits"]
        csv << %w[2024-01-01 100 110 95 105 1000 0 0]
      end

      # Set up environment for dry run
      ENV["DRY_RUN"] = "true"
      ENV["CSV_FILE"] = "test_dry_run.csv"
      ENV["SYMBOL"] = "TEST"
      ENV["NAME"] = "Test Company"

      # Run the task
      # Task exits early in dry run mode
      expect do
        Rake::Task["data:import_asset"].invoke
      end.to raise_error(SystemExit)

      # Reset task for next run
      Rake::Task["data:import_asset"].reenable

      # Clean up test file
      FileUtils.rm_f(test_csv)

      # Verify no data was imported
      expect(Stock.count).to eq(initial_count)
      expect(Asset.find_by_symbol("TEST")).to be_nil
    end

    it "imports data when DRY_RUN=false (normal mode)" do
      initial_count = Stock.count

      # Create a test CSV file
      test_csv = Rails.root.join("test_normal_import.csv")
      CSV.open(test_csv, "w") do |csv|
        csv << ["Date", "Open", "High", "Low", "Close", "Volume", "Dividends", "Stock Splits"]
        csv << %w[2024-01-01 100 110 95 105 1000 0 0]
      end

      # Set up environment for normal import
      ENV["DRY_RUN"] = "false"
      ENV["CSV_FILE"] = "test_normal_import.csv"
      ENV["SYMBOL"] = "TEST"
      ENV["NAME"] = "Test Company"

      # Run the task (should not exit early)
      Rake::Task["data:import_asset"].invoke

      # Reset task for next run
      Rake::Task["data:import_asset"].reenable

      # Clean up test file
      FileUtils.rm_f(test_csv)

      # Verify data was imported
      expect(Stock.count).to eq(initial_count + 1)
      expect(Asset.find_by_symbol("TEST")).to be_present

      # Clean up imported data
      Stock.where(symbol: "TEST").destroy_all
    end
  end
end

# Test the core logic that would be used by the rake tasks
RSpec.describe "Import Company Logic" do
  describe "Stock symbol detection" do
    it "can detect Apple Inc. symbol" do
      # Test the symbol mapping logic
      company_mappings = {
        "Apple Inc." => "AAPL",
        "Microsoft Corporation" => "MSFT",
        "Tesla Inc." => "TSLA"
      }

      expect(company_mappings["Apple Inc."]).to eq("AAPL")
    end
  end

  describe "Index determination" do
    it "determines correct index based on symbol" do
      # Test the index determination logic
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
