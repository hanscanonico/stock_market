# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::SyncService do
  let(:symbol) { "AAPL" }

  def sync(**overrides)
    described_class.call(symbol: symbol, name: "Apple Inc.", category: "stock", **overrides)
  end

  context "with an asset we have never synced" do
    before { price_source.add_rows(symbol, [price_row(Date.new(2024, 1, 2)), price_row(Date.new(2024, 1, 3), close: 107.0)]) }

    it "creates the asset and stores its rows" do
      asset = sync

      expect(asset).to be_persisted
      expect(asset).to have_attributes(symbol: symbol, name: "Apple Inc.", category: "stock", asset_values_count: 2)
      expect(asset.asset_values.order(:date).pluck(:date, :close))
        .to eq([[Date.new(2024, 1, 2), 105.0], [Date.new(2024, 1, 3), 107.0]])
    end

    it "asks for the full history" do
      sync

      expect(price_source.requests).to eq([{ symbol: symbol, since: nil }])
    end

    it "refreshes the price cache and stamps last_synced_at" do
      asset = sync.reload

      expect(asset).to have_attributes(current_price: 107.0, current_price_date: Date.new(2024, 1, 3))
      expect(asset.last_synced_at).to be_within(1.minute).of(Time.current)
    end

    it "assigns the currency for the symbol" do
      expect(sync.currency).to eq("USD")
    end

    context "with a coin whose ticker once belonged to another one" do
      let(:symbol) { "SUI20947-USD" }

      it "stores only the coin's own bars" do
        price_source.add_rows(symbol, [price_row(Date.new(2023, 5, 2), close: 101.0), price_row(Date.new(2023, 5, 3))])

        expect(sync(name: "Sui", category: "crypto").asset_values.pluck(:date)).to eq([Date.new(2023, 5, 3)])
      end
    end

    context "with a forex pair" do
      let(:symbol) { "EURUSD=X" }

      it "assigns the base and quote currencies" do
        asset = sync(name: "EUR/USD", category: "foreign_exchange")

        expect(asset.currency).to eq("USD")
        expect(asset.assetable).to have_attributes(base_currency: "EUR", quote_currency: "USD")
      end
    end

    it "gives the asset the description it was handed" do
      expect(sync(description: "Makes phones").description).to eq("Makes phones")
    end
  end

  context "with an asset that has prices" do
    let!(:asset) { create(:stock, symbol: symbol, name: "Old Name", currency: "EUR", description: "Kept") }

    def store_price_on(date)
      create(:stock_value, asset: asset, date: date)
      Asset.reset_counters(asset.id, :asset_values)
    end

    def store_bars(*rows)
      rows.each { |row| create(:stock_value, asset: asset, **row.slice(:date, :open, :high, :low, :close, :volume)) }
      Asset.reset_counters(asset.id, :asset_values)
    end

    def stored_bars
      asset.asset_values.order(:date).pluck(:date, :close)
    end

    it "rewrites a newest bar the source has revised" do
      store_bars(price_row(Date.current - 3))
      price_source.add_rows(symbol, [price_row(Date.current - 3, close: 104.0), price_row(Date.current - 2)])

      synced = sync

      expect(stored_bars).to eq([[Date.current - 3, 104.0], [Date.current - 2, 105.0]])
      expect(synced.asset_values_count).to eq(2)
      expect(price_source.requests.size).to eq(1)
    end

    context "with older stored bars the source has since adjusted" do
      let(:split_adjusted_history) do
        [price_row(Date.current - 100, close: 40.0), price_row(Date.current - 5, close: 50.0),
         price_row(Date.current - 4, close: 51.0), price_row(Date.current - 3, close: 52.0)]
      end

      before do
        store_bars(price_row(Date.current - 5, close: 100.0), price_row(Date.current - 4, close: 102.0))
        price_source.add_rows(symbol, split_adjusted_history)
      end

      it "re-fetches the full history and stores it in place of the old bars" do
        synced = sync

        expect(price_source.requests.last).to eq(symbol: symbol, since: nil)
        expect(stored_bars).to eq(split_adjusted_history.map { |row| [row[:date], row[:close]] })
        expect(synced).to have_attributes(asset_values_count: 4, current_price: 52.0)
      end

      it "drops bars the source no longer has but keeps those older than its history" do
        store_bars(price_row(Date.current - 200, close: 30.0), price_row(Date.current - 50, close: 0.5))

        sync

        expect(stored_bars.first).to eq([Date.current - 200, 30.0])
        expect(stored_bars.map(&:first)).not_to include(Date.current - 50)
        expect(asset.reload.asset_values_count).to eq(5)
      end
    end

    [[100.0, 100.0001, 1], [100.0, 100.0002, 2], [0.0032, 0.00320032, 1], [0.0032, 0.00315733, 2]].each do |stored, close, requests|
      it "makes #{requests} request(s) for an older bar stored at #{stored} and now sent as #{close}" do
        store_bars(price_row(Date.current - 5, close: stored), price_row(Date.current - 4))
        price_source.add_rows(symbol, [price_row(Date.current - 5, close: close), price_row(Date.current - 4)])

        sync

        expect(price_source.requests.size).to eq(requests)
      end
    end

    it "keeps the asset, renames it, and leaves its currency and description alone" do
      store_price_on(10.days.ago.to_date)
      price_source.add_rows(symbol, [price_row(Date.current)])

      expect { sync }.not_to change(Asset, :count)
      expect(asset.reload).to have_attributes(name: "Apple Inc.", currency: "EUR", description: "Kept")
    end

    it "replaces its description with the one it was handed" do
      store_price_on(10.days.ago.to_date)
      price_source.add_rows(symbol, [price_row(Date.current)])

      expect(sync(description: "Makes phones").description).to eq("Makes phones")
    end

    context "with its full history asked for" do
      it "replaces its history from a full fetch, revised or not" do
        store_bars(price_row(Date.current - 50, close: 0.5), price_row(Date.current - 3))
        price_source.add_rows(symbol, [price_row(Date.current - 60), price_row(Date.current - 3)])

        sync(history: :full)

        expect(price_source.requests).to eq([{ symbol: symbol, since: nil }])
        expect(stored_bars.map(&:first)).to eq([Date.current - 60, Date.current - 3])
      end
    end

    context "with rows to merge, as from a backfill file" do
      it "stores them over its own without re-reading, replacing or calling it stale" do
        store_bars(price_row(Date.current - 400), price_row(Date.current - 200), price_row(Date.current - 10))
        price_source.add_rows(symbol, [price_row(Date.current - 500), price_row(Date.current - 400, close: 99.0)])

        sync(history: :merge)

        expect(price_source.requests).to eq([{ symbol: symbol, since: nil }])
        expect(stored_bars).to eq([[Date.current - 500, 105.0], [Date.current - 400, 99.0],
                                   [Date.current - 200, 105.0], [Date.current - 10, 105.0]])
      end
    end

    context "with bars the source keeps on a wrong scale" do
      let(:symbol) { "DHR" }
      let(:spin_off_days) { [Date.new(2016, 7, 1), Date.new(2016, 7, 5)] }

      def source_rows(before_spin_off)
        [price_row(Date.new(2016, 6, 30), close: 41.3246), price_row(spin_off_days.first, close: before_spin_off),
         price_row(spin_off_days.last, close: 67.4936), price_row(Date.current - 3, close: 237.0)]
      end

      it "keeps them rescaled through a full refresh" do
        store_bars(price_row(Date.current - 3, close: 237.0))
        price_source.add_rows(symbol, source_rows(41.8647))

        sync(history: :full)

        expect(stored_bars.first(3)).to eq([[Date.new(2016, 6, 30), 64.6673], [spin_off_days.first, 65.5124],
                                            [spin_off_days.last, 67.4936]])
      end

      it "takes them as given once the source has rescaled them itself" do
        price_source.add_rows(symbol, source_rows(65.5))

        sync(history: :full)

        expect(stored_bars.first(2).map(&:last)).to eq([41.3246, 65.5])
      end

      it "re-reads rescaled bars without taking them for a revision" do
        rescale = BarRescale.new(from: nil, through: Date.current - 6, factor: 2.to_d,
                                 volume_factor: 1.to_d, jump_on: Date.current - 5, jump: 1.6.to_d)
        stub_const("BarRescale::REGISTRY", { symbol => [rescale] })
        store_bars(price_row(Date.current - 6, close: 100.0), price_row(Date.current - 5, close: 80.0))
        price_source.add_rows(symbol, [price_row(Date.current - 6, close: 50.0), price_row(Date.current - 5, close: 80.0),
                                       price_row(Date.current - 4, close: 81.0)])

        sync

        expect(price_source.requests.size).to eq(1)
        expect(stored_bars.map(&:last)).to eq([100.0, 80.0, 81.0])
      end
    end

    it "takes the currency the source quotes it in" do
      store_price_on(Date.current - 3)
      price_source.add_rows(symbol, [price_row(Date.current - 2, currency: "USD")])

      expect(sync).to have_attributes(currency: "USD", asset_values_count: 2)
    end

    it "re-reads the 30 days before its newest bar" do
      store_price_on(Date.current - 6)
      price_source.add_rows(symbol, [price_row(Date.current)])

      sync

      expect(price_source.requests.sole[:since]).to eq(Date.current - 36)
    end

    it "re-reads the 30 days before its newest bar after a long gap too" do
      store_price_on(Date.current - 40)
      price_source.add_rows(symbol, [price_row(Date.current)])

      sync

      expect(price_source.requests.sole[:since]).to eq(Date.current - 70)
    end

    context "with a newest bar a week old" do
      before { store_price_on(Date.current - 7) }

      it "counts a re-read with nothing newer as no data" do
        price_source.add_rows(symbol, [price_row(Date.current - 7)])

        expect { sync }.to raise_error(PriceSources::NoDataError, /AAPL: no bar after/)
        expect(asset.reload.last_synced_at).to be_nil
      end
    end

    it "counts rows it already has as a success" do
      store_price_on(Date.current - 3)
      price_source.add_rows(symbol, [price_row(Date.current - 3)])

      expect(sync.last_synced_at).to be_within(1.minute).of(Time.current)
    end
  end

  describe "row validation" do
    let(:good_row) { price_row(Date.new(2024, 1, 2)) }

    def stored_dates
      Asset.find_by!(symbol: symbol).asset_values.pluck(:date)
    end

    {
      "a missing date" => { date: nil },
      "an unparseable date" => { date: "not-a-date" },
      "a date in the future" => { date: Date.new(2090, 1, 1) },
      "a non-numeric price" => { open: nil },
      "a missing volume" => { volume: nil },
      "a negative value" => { close: -1.0 },
      "a zero close" => { open: 0.0, high: 0.0, low: 0.0, close: 0.0 },
      "high below low" => { high: 80.0 }
    }.each do |label, change|
      it "rejects a row with #{label}" do
        price_source.add_rows(symbol, [good_row, price_row(Date.new(2024, 1, 3)).merge(change)])

        sync

        expect(stored_dates).to eq([good_row[:date]])
      end
    end

    it "drops price-less placeholder rows" do
      placeholder = { date: Date.new(2024, 1, 3), volume: 2_212_100, dividends: 0.0, stock_splits: 0.0 }
      price_source.add_rows(symbol, [good_row, placeholder])

      sync

      expect(stored_dates).to eq([good_row[:date]])
    end

    it "rounds prices half up to four decimals" do
      price_source.add_rows(symbol, [price_row(good_row[:date], open: 100.00005, high: 110.00004, low: 99.00005, close: 105.00005)])

      expect(sync.asset_values.sole).to have_attributes(open: 100.0001, high: 110.0, low: 99.0001, close: 105.0001)
    end

    it "keeps six significant digits of prices under one unit" do
      price_source.add_rows(symbol, [price_row(good_row[:date], open: 0.051234567, high: 1.0, low: 0.0031234567, close: 0.0031573253)])

      expect(sync.asset_values.sole).to have_attributes(open: BigDecimal("0.0512346"), high: 1.0,
                                                        low: BigDecimal("0.00312346"), close: BigDecimal("0.00315733"))
      expect(Asset.find_by!(symbol: symbol).current_price).to eq(BigDecimal("0.00315733"))
    end

    it "fills a zero open, high and low from the close" do
      price_source.add_rows(symbol, [price_row(good_row[:date], open: 0.0, high: 0.0, low: 0.0)])

      expect(sync.asset_values.sole).to have_attributes(open: 105.0, high: 105.0, low: 105.0, close: 105.0)
    end

    it "fills a lone zero low without breaking the day's range" do
      price_source.add_rows(symbol, [price_row(good_row[:date], open: 100.0, high: 110.0, low: 0.0)])

      expect(sync.asset_values.sole).to have_attributes(open: 100.0, high: 110.0, low: 100.0, close: 105.0)
    end

    it "widens the day's range to a close above the high" do
      price_source.add_rows(symbol, [price_row(good_row[:date], open: 100.0, high: 102.0, low: 99.0)])

      expect(sync.asset_values.sole).to have_attributes(open: 100.0, high: 105.0, low: 99.0, close: 105.0)
    end

    it "widens the day's range to a close below the low" do
      price_source.add_rows(symbol, [price_row(good_row[:date], open: 108.0, high: 110.0, low: 107.0)])

      expect(sync.asset_values.sole).to have_attributes(open: 108.0, high: 110.0, low: 105.0, close: 105.0)
    end

    it "keeps the first of two rows for the same date" do
      price_source.add_rows(symbol, [good_row, price_row(good_row[:date], close: 999.0)])

      expect(sync.asset_values.sole.close).to eq(105.0)
    end
  end

  describe "failures" do
    shared_examples "a failed sync of a new asset" do |error_class, message|
      it "raises and leaves no asset behind" do
        expect { sync }.to raise_error(error_class, message)
        expect(Asset.find_by(symbol: symbol)).to be_nil
        expect(Assets::Stock.count).to eq(0)
      end
    end

    shared_examples "a failed sync of an existing asset" do |error_class, message|
      let(:synced_at) { Time.zone.local(2026, 1, 2, 3, 4, 5) }
      let!(:asset) { create(:stock, symbol: symbol, name: "Apple Inc.", last_synced_at: synced_at) }

      it "raises, keeps the asset and leaves last_synced_at alone" do
        expect { sync }.to raise_error(error_class, message)
        expect(asset.reload.last_synced_at).to eq(synced_at)
      end
    end

    context "with a symbol the source has no data for" do
      it_behaves_like "a failed sync of a new asset", PriceSources::NoDataError, /No data found for symbol: AAPL/
      it_behaves_like "a failed sync of an existing asset", PriceSources::NoDataError, /No data found for symbol: AAPL/
    end

    context "with a transient fetch failure" do
      before { price_source.fail_with(symbol, PriceSources::FetchError.new("yahoo is down")) }

      it_behaves_like "a failed sync of a new asset", PriceSources::FetchError, "yahoo is down"
      it_behaves_like "a failed sync of an existing asset", PriceSources::FetchError, "yahoo is down"
    end

    context "with an empty result" do
      before { price_source.add_rows(symbol, []) }

      it_behaves_like "a failed sync of a new asset", PriceSources::FetchError, /returned no rows/
      it_behaves_like "a failed sync of an existing asset", PriceSources::FetchError, /returned no rows/
    end

    context "with rows that are all unusable" do
      before { price_source.add_rows(symbol, [price_row(nil), price_row("not-a-date")]) }

      it_behaves_like "a failed sync of a new asset", PriceSources::NoDataError, /no usable rows among 2/
      it_behaves_like "a failed sync of an existing asset", PriceSources::NoDataError, /no usable rows among 2/
    end
  end

  it "uses the source it is handed over the default" do
    other_source = PriceSources::InMemory.new
    other_source.add_rows(symbol, [price_row(Date.new(2024, 1, 2))])

    sync(price_source: other_source)

    expect(other_source.requests.size).to eq(1)
    expect(price_source.requests).to be_empty
  end
end
