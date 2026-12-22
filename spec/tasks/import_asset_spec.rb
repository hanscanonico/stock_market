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

      context "with DRY_RUN=TRUE in capitals" do
        it "previews without importing data the source holds" do
          price_source.add_rows("TEST", [price_row(Date.new(2024, 1, 2))])
          ENV["DRY_RUN"] = "TRUE"
          ENV["SYMBOL"] = "TEST"

          expect do
            Rake::Task["data:import_asset"].invoke
          end.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(0) }

          Rake::Task["data:import_asset"].reenable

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

  describe "data:import_asset asset name" do
    let(:task) { Rake::Task["data:import_asset"] }

    before { task.reenable }

    after do
      task.reenable
      %w[COMPANY SYMBOL NAME].each { |key| ENV.delete(key) }
    end

    def run_import(env)
      env.each { |key, value| ENV[key] = value }
      expect { task.invoke }.not_to raise_error
    end

    def stored_name(symbol)
      Asset.find_by_symbol(symbol).name
    end

    context "with a stored asset" do
      before do
        create(:stock, symbol: "ZEPH", name: "Zephyr Robotics Holdings")
        price_source.add_rows("ZEPH", [price_row(Date.new(2024, 1, 2))])
      end

      it "keeps its name for a COMPANY in another case" do
        run_import("COMPANY" => "zephyr robotics holdings")

        expect(stored_name("ZEPH")).to eq("Zephyr Robotics Holdings")
      end

      it "keeps its name for SYMBOL alone" do
        run_import("SYMBOL" => "ZEPH")

        expect(stored_name("ZEPH")).to eq("Zephyr Robotics Holdings")
      end

      it "takes the name given in NAME" do
        run_import("SYMBOL" => "ZEPH", "NAME" => "Zephyr Robotics")

        expect(stored_name("ZEPH")).to eq("Zephyr Robotics")
      end

      it "uses SYMBOL for a blank COMPANY" do
        run_import("COMPANY" => "", "SYMBOL" => "ZEPH")

        expect(AssetSyncAttempt.sole.symbol).to eq("ZEPH")
      end

      it "imports nothing for a blank COMPANY alone" do
        ENV["COMPANY"] = ""

        expect { task.invoke }.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(1) }

        expect(AssetSyncAttempt.count).to eq(0)
      end
    end

    context "with a new asset" do
      it "names it after the symbol for SYMBOL alone" do
        price_source.add_rows("NEWCO", [price_row(Date.new(2024, 1, 2))])

        run_import("SYMBOL" => "NEWCO")

        expect(stored_name("NEWCO")).to eq("NEWCO")
      end

      it "names it after a built-in COMPANY alias" do
        price_source.add_rows("CAP.PA", [price_row(Date.new(2024, 1, 2))])

        run_import("COMPANY" => "Capgemini")

        expect(stored_name("CAP.PA")).to eq("Capgemini")
      end
    end
  end

  describe "data:import_asset COMPANY lookup" do
    let(:task) { Rake::Task["data:import_asset"] }

    before { task.reenable }

    after do
      task.reenable
      %w[COMPANY NAME].each { |key| ENV.delete(key) }
    end

    def refused_lines(env)
      env.each { |key, value| ENV[key] = value }
      printed = StringIO.new
      original_stdout = $stdout
      $stdout = printed
      expect { task.invoke }.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(1) }
      expect(AssetSyncAttempt.count).to eq(0)
      printed.string.lines.map(&:chomp)
    ensure
      $stdout = original_stdout
    end

    context "with the text inside an unrelated name" do
      before do
        create(:stock, symbol: "CPT", name: "Camden Property Trust")
        price_source.add_rows("CPT", [price_row(Date.new(2024, 1, 2))])
      end

      it "lists that name and imports nothing" do
        expect(refused_lines("COMPANY" => "AMD"))
          .to include("CPT  Camden Property Trust", a_string_including("Otherwise use the company's own ticker"))
        expect(Asset.find_by_symbol("CPT").name).to eq("Camden Property Trust")
      end

      it "renames nothing given a NAME" do
        expect(refused_lines("COMPANY" => "AMD", "NAME" => "Advanced Micro Devices Inc."))
          .to include("CPT  Camden Property Trust")
        expect(Asset.find_by_symbol("CPT").name).to eq("Camden Property Trust")
      end
    end

    context "with more than ten names that contain the text" do
      before { 11.downto(1) { |n| create(:stock, symbol: "ZR#{n.to_s.rjust(2, '0')}", name: "Zephyr Robotics #{n}") } }

      it "lists the first ten by symbol" do
        expected = (1..10).map { |n| "ZR#{n.to_s.rjust(2, '0')}  Zephyr Robotics #{n}" }

        expect(refused_lines("COMPANY" => "robotics").grep(/\AZR/)).to eq(expected)
      end
    end

    context "with one name that contains the text" do
      before do
        create(:stock, symbol: "ZEPH", name: "Zephyr Robotics Holdings")
        price_source.add_rows("ZEPH", [price_row(Date.new(2024, 1, 2))])
      end

      it "lists it instead of importing it" do
        expect(refused_lines("COMPANY" => "Robotics")).to include("ZEPH  Zephyr Robotics Holdings")
      end
    end

    context "with the exact name in another case" do
      before do
        create(:stock, symbol: "ZEPH", name: "Zephyr Robotics Holdings")
        create(:stock, symbol: "ZEPH2", name: "Zephyr Robotics Holdings II")
        price_source.add_rows("ZEPH", [price_row(Date.new(2024, 1, 2))])
        ENV["COMPANY"] = "zephyr robotics holdings"
      end

      it "imports that asset after printing its symbol and stored name" do
        expect { expect { task.invoke }.not_to raise_error }
          .to output(/Found stock symbol: ZEPH\n.*Stored name: Zephyr Robotics Holdings\n.*Import completed/m)
          .to_stdout

        expect(AssetSyncAttempt.sole.symbol).to eq("ZEPH")
      end
    end

    context "with two assets of the same name" do
      before do
        create(:stock, symbol: "ZEPA", name: "Zephyr")
        create(:stock, symbol: "ZEPB", name: "zephyr")
      end

      it "lists both and imports neither" do
        expect(refused_lines("COMPANY" => "Zephyr")).to include("ZEPA  Zephyr", "ZEPB  zephyr")
      end
    end

    context "with %, _ or \\ in the text" do
      before do
        create(:stock, symbol: "ZEPH", name: "Zephyr Robotics Holdings")
        create(:stock, symbol: "ABH", name: "AB Holdings")
      end

      it "matches them only as themselves" do
        ["%", "Zephy_", "A\\B"].each do |company|
          task.reenable
          expect(refused_lines("COMPANY" => company)).to include("❌ Could not find stock symbol for '#{company}'")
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

      it "returns nil for an unknown company" do
        expect(find_stock_symbol("No Such Company")).to be_nil
      end
    end

    describe "COMPANY with DRY_RUN=true" do
      before do
        create(:stock, symbol: "ZEPH", name: "Zephyr Robotics Holdings")
        ENV["COMPANY"] = company
        ENV["DRY_RUN"] = "true"
      end

      after do
        Rake::Task["data:import_asset"].reenable
        ENV.delete("COMPANY")
        ENV.delete("DRY_RUN")
      end

      def run_import
        Rake::Task["data:import_asset"].invoke
      end

      context "with a stored company" do
        let(:company) { "Zephyr Robotics Holdings" }

        it "previews an incremental import of its symbol without importing" do
          expect do
            expect { run_import }.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(0) }
          end.to output(/Found stock symbol: ZEPH.*Mode: incremental/m).to_stdout

          expect(Asset.count).to eq(1)
        end
      end

      context "with an unknown company" do
        let(:company) { "No Such Company" }

        it "says it found no symbol and exits 1" do
          expect do
            expect { run_import }.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(1) }
          end.to output(/Could not find stock symbol for 'No Such Company'/).to_stdout
        end
      end
    end
  end
end
