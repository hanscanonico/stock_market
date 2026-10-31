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

    it "keeps the asset, renames it, and leaves its currency and description alone" do
      store_price_on(10.days.ago.to_date)
      price_source.add_rows(symbol, [price_row(Date.current)])

      expect { sync(description: "Ignored") }.not_to change(Asset, :count)
      expect(asset.reload).to have_attributes(name: "Apple Inc.", currency: "EUR", description: "Kept")
    end

    it "re-reads the last 30 days while its latest price is under 7 days old" do
      store_price_on(Date.current - 6)
      price_source.add_rows(symbol, [price_row(Date.current)])

      sync

      expect(price_source.requests.sole[:since]).to eq(Date.current - 30)
    end

    it "asks only for dates after its latest price once that is 7 days old" do
      store_price_on(Date.current - 7)
      price_source.add_rows(symbol, [price_row(Date.current)])

      sync

      expect(price_source.requests.sole[:since]).to eq(Date.current - 6)
    end

    it "adds new rows without touching the ones it has" do
      store_price_on(Date.current - 3)
      stored_close = asset.asset_values.sole.close
      price_source.add_rows(symbol, [price_row(Date.current - 3, close: 999.0), price_row(Date.current - 2)])

      synced = sync

      expect(synced.asset_values.order(:date).pluck(:close)).to eq([stored_close, 105.0])
      expect(synced.asset_values_count).to eq(2)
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
