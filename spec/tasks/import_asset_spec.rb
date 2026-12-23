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

    # Rake re-raises a stored SystemExit on the next invoke until reenabled.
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
      expect(attempt.category).to eq(Asset.category_for_symbol(symbol))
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
      task.invoke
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
        expect { task.invoke }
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

        it "previews an import of its symbol without importing" do
          expect do
            expect { run_import }.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(0) }
          end.to output(/Found stock symbol: ZEPH.*Mode: auto/m).to_stdout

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

  describe "data:import_asset options" do
    let(:task) { Rake::Task["data:import_asset"] }
    let(:keys) { %w[COMPANY SYMBOL NAME CSV_FILE DESCRIPTION CATEGORY MODE DRY_RUN] }
    let(:latest) { Date.current - 3 }

    before { task.reenable }

    after do
      task.reenable
      keys.each { |key| ENV.delete(key) }
    end

    def printed_by(env, status = nil)
      env.each { |key, value| ENV[key] = value }
      printed = StringIO.new
      original_stdout = $stdout
      $stdout = printed
      if status
        expect { task.invoke }.to raise_error(SystemExit) { |exit| expect(exit.status).to eq(status) }
      else
        task.invoke
      end
      printed.string
    ensure
      $stdout = original_stdout
    end

    def refused(env)
      output = printed_by(env, 1)
      expect(AssetSyncAttempt.count).to eq(0)
      output
    end

    def store_zeph(**attributes)
      create(:stock, symbol: "ZEPH", name: "Zephyr", description: "Old text", **attributes).tap do |asset|
        create(:stock_value, asset: asset, date: latest)
        Asset.reset_counters(asset.id, :asset_values)
      end
    end

    context "with a stored asset" do
      let!(:asset) { store_zeph }

      before { price_source.add_rows("ZEPH", [price_row(latest - 40), price_row(latest), price_row(latest + 1)]) }

      it "re-reads recent bars by default" do
        printed_by("SYMBOL" => "ZEPH")

        expect(price_source.requests).to eq([{ symbol: "ZEPH", since: latest - 30 }])
      end

      it "re-reads the whole history for MODE=full" do
        printed_by("SYMBOL" => "ZEPH", "MODE" => "full")

        expect(price_source.requests).to eq([{ symbol: "ZEPH", since: nil }])
      end

      it "previews the whole history for MODE=full with DRY_RUN" do
        expect(printed_by({ "SYMBOL" => "ZEPH", "MODE" => "full", "DRY_RUN" => "true" }, 0))
          .to include("Mode: full", "Fetch the full history and replace")
        expect(price_source.requests).to be_empty
      end

      it "replaces its description with DESCRIPTION" do
        printed_by("SYMBOL" => "ZEPH", "DESCRIPTION" => "New text")

        expect(asset.reload.description).to eq("New text")
      end

      it "previews the new description with DRY_RUN" do
        expect(printed_by({ "SYMBOL" => "ZEPH", "DESCRIPTION" => "New text", "DRY_RUN" => "true" }, 0))
          .to include("Description: New text")
      end

      it "keeps its description without DESCRIPTION" do
        printed_by("SYMBOL" => "ZEPH", "DESCRIPTION" => "")

        expect(asset.reload.description).to eq("Old text")
      end

      it "finds it from a SYMBOL in lowercase" do
        expect { printed_by("SYMBOL" => "zeph") }.not_to change(Asset, :count)

        expect(AssetSyncAttempt.sole.symbol).to eq("ZEPH")
      end

      it "finds a symbol stored in lowercase from one in capitals" do
        asset.update!(symbol: "zeph")
        price_source.add_rows("zeph", [price_row(latest + 1)])

        expect { printed_by("SYMBOL" => "ZEPH") }.not_to change(Asset, :count)

        expect(AssetSyncAttempt.sole.symbol).to eq("zeph")
      end

      it "previews the stored symbol for a SYMBOL in lowercase with DRY_RUN" do
        expect(printed_by({ "SYMBOL" => "zeph", "DRY_RUN" => "true" }, 0)).to include("Symbol: ZEPH")
      end

      it "prefers the exact symbol over one in another case" do
        create(:stock, symbol: "zeph", name: "Lowercase Zephyr")
        price_source.add_rows("zeph", [price_row(latest + 1)])

        %w[zeph ZEPH].each do |symbol|
          task.reenable
          printed_by("SYMBOL" => symbol)
        end

        expect(AssetSyncAttempt.order(:id).pluck(:symbol)).to eq(%w[zeph ZEPH])
      end

      it "re-reads recent bars for a blank MODE" do
        printed_by("SYMBOL" => "ZEPH", "MODE" => "")

        expect(price_source.requests).to eq([{ symbol: "ZEPH", since: latest - 30 }])
      end

      it "previews an update that keeps its name and description with DRY_RUN" do
        expect(printed_by({ "SYMBOL" => "ZEPH", "DRY_RUN" => "true" }, 0))
          .to include("Asset already exists in database with 1 records", "Latest date: #{latest}", "Name: Zephyr",
                      "Description: Old text (kept)", "Update the stored ZEPH", "Re-read from 30 days before")
      end

      it "accepts a CATEGORY equal to its own" do
        printed_by("SYMBOL" => "ZEPH", "CATEGORY" => "stock")

        expect(AssetSyncAttempt.sole).to be_status_succeeded
      end

      it "previews a blank description as none with DRY_RUN" do
        asset.update!(description: "")

        expect(printed_by({ "SYMBOL" => "ZEPH", "DRY_RUN" => "true" }, 0)).to include("Description: none (kept)")
      end

      it "previews with DRY_RUN=1 instead of importing" do
        expect(printed_by({ "SYMBOL" => "ZEPH", "DRY_RUN" => "1" }, 0)).to include("Dry run completed")
        expect(price_source.requests).to be_empty
      end

      it "refuses a CATEGORY other than its own, with DRY_RUN too" do
        [{}, { "DRY_RUN" => "true" }].each do |env|
          task.reenable
          expect(refused(env.merge("SYMBOL" => "ZEPH", "CATEGORY" => "crypto")))
            .to include("ZEPH is stored as a stock; CATEGORY only applies to a new asset")
        end
      end
    end

    context "with two stored symbols that differ from SYMBOL only in case" do
      before do
        %w[zeph ZEPH].each { |symbol| create(:stock, symbol: symbol) }
        price_source.add_rows("ZEPH", [price_row(latest)])
      end

      it "updates the first of them in byte order, capitals first" do
        printed_by("SYMBOL" => "Zeph")

        expect(AssetSyncAttempt.sole.symbol).to eq("ZEPH")
      end
    end

    context "with a stored asset of a category its symbol does not suggest" do
      before do
        create(:crypto, symbol: "ZEPC").tap { |asset| create(:stock_value, asset: asset, date: latest) }
        price_source.add_rows("ZEPC", [price_row(latest)])
      end

      it "syncs it under its stored category" do
        printed_by("SYMBOL" => "ZEPC")

        expect(AssetSyncAttempt.sole.category).to eq("crypto")
      end

      it "previews its stored category with DRY_RUN" do
        expect(printed_by({ "SYMBOL" => "ZEPC", "DRY_RUN" => "true" }, 0)).to match(/Category: crypto$/)
      end
    end

    context "with a stored asset whose source has no bar after its week-old newest one" do
      let(:latest) { Date.current - 20 }

      before do
        store_zeph
        price_source.add_rows("ZEPH", [price_row(latest - 40), price_row(latest)])
      end

      it "refuses the recent re-read of the default MODE" do
        printed_by({ "SYMBOL" => "ZEPH" }, 1)

        expect(AssetSyncAttempt.sole).to be_status_failed
      end

      it "accepts its old bars for MODE=full" do
        printed_by("SYMBOL" => "ZEPH", "MODE" => "full")

        expect(AssetSyncAttempt.sole).to be_status_succeeded
      end
    end

    context "with a new asset" do
      before { price_source.add_rows("NEWCO", [price_row(latest)]) }

      it "stores a SYMBOL in lowercase in capitals" do
        printed_by("SYMBOL" => "newco")

        expect(Asset.pluck(:symbol)).to eq(["NEWCO"])
      end

      it "detects the category of a blank CATEGORY" do
        price_source.add_rows("^ZEPH", [price_row(latest)])
        printed_by("SYMBOL" => "^ZEPH", "CATEGORY" => "")

        expect(Asset.find_by_symbol("^ZEPH").category).to eq("index")
      end

      it "previews a detected category for a blank CATEGORY with DRY_RUN" do
        expect(printed_by({ "SYMBOL" => "^ZEPH", "CATEGORY" => "", "DRY_RUN" => "true" }, 0))
          .to include("Category: index (auto-detected)")
      end

      it "stores it under a CATEGORY given" do
        printed_by("SYMBOL" => "NEWCO", "CATEGORY" => "crypto")

        expect(Asset.find_by_symbol("NEWCO").category).to eq("crypto")
      end

      it "previews its creation and full history with DRY_RUN" do
        printed = printed_by({ "SYMBOL" => "NEWCO", "DRY_RUN" => "true" }, 0)

        expect(printed).to include("New asset detected", "Description: NEWCO (NEWCO)", "Create a new asset",
                                   "• Fetch the full history\n")
        expect(printed).not_to include("Re-read")
      end
    end

    context "with a CSV_FILE for a stored asset" do
      let(:csv_dir) { Dir.mktmpdir }
      let(:csv_path) { File.join(csv_dir, "zeph.csv") }
      let(:env) { { "CSV_FILE" => csv_path, "SYMBOL" => "ZEPH", "NAME" => "Zephyr" } }

      before do
        store_zeph.asset_values.update_all(date: Date.new(2024, 1, 3))
        create(:stock_value, asset: Asset.find_by_symbol("ZEPH"), date: Date.new(2024, 1, 2), close: 50)
        File.write(csv_path, "Date,Open,High,Low,Close,Volume\n2024-01-02,100,110,95,105,1000\n" \
                             "2024-01-05,100,110,95,105,1000\n")
      end

      after { FileUtils.rm_rf(csv_dir) }

      it "adds or overwrites the file's rows and keeps the stored bars it lacks" do
        printed_by(env)

        expect(Asset.find_by_symbol("ZEPH").asset_values.order(:date).pluck(:date, :close))
          .to eq([[Date.new(2024, 1, 2), 105], [Date.new(2024, 1, 3), 100], [Date.new(2024, 1, 5), 105]])
      end

      it "previews the file's rows with DRY_RUN, for a new asset too" do
        %w[ZEPH NEWCO].each do |symbol|
          task.reenable
          expect(printed_by(env.merge("SYMBOL" => symbol, "DRY_RUN" => "true"), 0))
            .to include("Add or overwrite the rows of #{csv_path}")
        end
      end
    end

    context "with options the task refuses" do
      let(:csv_dir) { Dir.mktmpdir }
      let(:csv_path) { File.join(csv_dir, "zeph.csv") }

      before do
        price_source.add_rows("ZEPH", [price_row(latest)])
        File.write(csv_path, "Date,Open,High,Low,Close,Volume\n2024-01-02,100,110,95,105,1000\n")
      end

      after { FileUtils.rm_rf(csv_dir) }

      it "refuses a MODE other than auto or full" do
        %w[incremental csv nonsense].each do |mode|
          task.reenable
          expect(refused("SYMBOL" => "ZEPH", "MODE" => mode)).to include("Unknown MODE '#{mode}': use auto or full")
        end
      end

      it "refuses MODE=full with CSV_FILE" do
        expect(refused("CSV_FILE" => csv_path, "SYMBOL" => "ZEPH", "NAME" => "Zephyr", "MODE" => "full"))
          .to include("MODE=full re-reads the price source; a CSV_FILE only adds rows")
      end

      it "refuses COMPANY with SYMBOL or CSV_FILE" do
        [{ "SYMBOL" => "ZEPH" }, { "CSV_FILE" => csv_path, "SYMBOL" => "ZEPH", "NAME" => "Zephyr" },
         { "CSV_FILE" => csv_path }].each do |env|
          task.reenable
          keys.each { |key| ENV.delete(key) }
          expect(refused(env.merge("COMPANY" => "Apple"))).to include("COMPANY goes alone, without SYMBOL or CSV_FILE")
        end
        expect(Asset.count).to eq(0)
      end

      it "refuses a CSV_FILE without SYMBOL or NAME" do
        [{ "SYMBOL" => "ZEPH" }, { "NAME" => "Zephyr" }].each do |env|
          task.reenable
          keys.each { |key| ENV.delete(key) }
          expect(refused(env.merge("CSV_FILE" => csv_path))).to include("CSV_FILE requires SYMBOL and NAME")
        end
      end

      it "prints its usage without SYMBOL" do
        expect(refused({})).to include("Usage options:")
      end

      it "refuses a CSV_FILE that does not exist before renaming a stored asset" do
        asset = store_zeph
        [{}, { "DRY_RUN" => "true" }].each do |env|
          task.reenable
          expect(refused(env.merge("CSV_FILE" => "#{csv_dir}/missing.csv", "SYMBOL" => "ZEPH", "NAME" => "Renamed")))
            .to include("CSV_FILE #{csv_dir}/missing.csv does not exist")
        end
        expect(asset.reload.name).to eq("Zephyr")
      end

      it "refuses an unknown CATEGORY with the valid ones" do
        expect(refused("SYMBOL" => "ZEPH", "CATEGORY" => "bond"))
          .to include("Unknown CATEGORY 'bond': use one of #{Asset::CATEGORIES.join(', ')}")
        expect(Asset.count).to eq(0)
      end

      it "refuses with DRY_RUN as the real run would" do
        expect(refused("SYMBOL" => "ZEPH", "MODE" => "incremental", "DRY_RUN" => "true")).to include("Unknown MODE")
      end
    end
  end
end
