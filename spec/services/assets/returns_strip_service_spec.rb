# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ReturnsStripService do
  include ActiveSupport::Testing::TimeHelpers

  let(:asset) { create(:stock, symbol: "AAPL") }
  let(:today) { Date.new(2026, 5, 26) }

  it "counts months and years by the calendar, over a February 29 too" do
    starts = described_class::WINDOWS.to_h { |window| [window[:label], window[:anchor].call(Date.new(2028, 6, 26)).to_s] }
    expect(starts).to include("1M" => "2028-05-26", "3M" => "2028-03-26", "6M" => "2027-12-26", "1Y" => "2027-06-26",
                              "3Y" => "2025-06-26", "5Y" => "2023-06-26", "10Y" => "2018-06-26")
  end

  describe "#call" do
    context "when the asset has no values" do
      it "returns nil" do
        expect(described_class.call(asset: asset, today: today)).to be_nil
      end
    end

    context "with three years of synthetic history" do
      before do
        # Closes at 100 on 2023-01-01 ramping linearly to 200 on 2026-05-26.
        first_date = Date.new(2023, 1, 1)
        days = (today - first_date).to_i
        dates = (0..days).map { |offset| first_date + offset }
        seed_asset_values(asset, dates) do |date, _i|
          offset = (date - first_date).to_i
          close = 100.0 + (offset.to_f * 100.0 / days)
          { close: close, open: close, high: close, low: close, volume: 1 }
        end
      end

      it "returns a cell for every WINDOW" do
        cells = described_class.call(asset: asset, today: today)
        labels = cells.map { |cell| cell.fetch(:label) }
        expect(labels).to eq(%w[1W 1M 3M 6M YTD 1Y 3Y 5Y 10Y])
      end

      it "leaves out the returns that would start before the first close", :aggregate_failures do
        available, missing = described_class.call(asset: asset, today: today).partition { |cell| cell[:available] }
        expect(available.pluck(:label)).to eq(%w[1W 1M 3M 6M YTD 1Y 3Y])
        expect(missing.pluck(:label)).to eq(%w[5Y 10Y])
        expect(missing.pluck(:value, :from)).to all(eq([nil, nil]))
      end

      it "says which close each return counts from" do
        from = described_class.call(asset: asset, today: today).to_h { |cell| cell.values_at(:label, :from) }
        expect(from).to include("1W" => Date.new(2026, 5, 19), "6M" => Date.new(2025, 11, 26),
                                "YTD" => Date.new(2025, 12, 31), "1Y" => Date.new(2025, 5, 26))
      end

      it "reads the newest close and those the seven returns start from, not the years between" do
        asset
        expect(count_rows { described_class.call(asset: asset, today: today) }).to eq(8)
      end

      it "computes positive 1Y growth" do
        cells = described_class.call(asset: asset, today: today).index_by { |c| c[:label] }
        # Linear ramp 100→200 over ~1241 days; close 1Y ago is ~170.67, today 200.
        expect(cells["1Y"][:value]).to be_within(1.0).of(17.2)
      end
    end

    context "with a price newer than the last close" do
      let(:closes) { { "2021-05-20" => 50.0, "2026-05-15" => 80.0, "2026-05-25" => 100.0 } }

      before { seed_asset_values(asset, closes.keys.map(&:to_date)) { |_date, i| { close: closes.values[i] } } }

      def value_of(label, **newer)
        described_class.call(asset: asset, today: today, **newer).find { |cell| cell[:label] == label }[:value]
      end

      it "ends the returns there, the one that started before a long gap too", :aggregate_failures do
        expect([value_of("1W"), value_of("5Y")]).to eq([25.0, 100.0])
        expect([value_of("1W", newest: [today, 120.0]), value_of("5Y", newest: [today, 120.0])]).to eq([50.0, 140.0])
      end

      it "counts from the close of the day before it, unless a stored one covers that day", :aggregate_failures do
        new_year = Date.new(2027, 1, 1)
        [["2026-12-30", 25.0], ["2026-12-31", 50.0]].each do |last_stored, year_to_date|
          seed_asset_values(asset, [last_stored.to_date]) { { close: 100.0 } }
          expect(value_of("YTD", newest: [new_year, 150.0], close_before: 120.0, today: new_year)).to eq(year_to_date)
        end
      end

      it "leaves aside one that isn't newer" do
        expect(value_of("1W", newest: [today - 1, 120.0])).to eq(25.0)
      end
    end

    context "when target_currency differs from source_currency" do
      # EURUSD is USD per EUR, so USD→EUR divides by the rate: a rising EURUSD makes converted closes fall.
      let(:fx_pair) { create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD") }

      before do
        first_date = Date.new(2025, 1, 1)
        days = (today - first_date).to_i
        dates = (0..days).map { |offset| first_date + offset }

        seed_asset_values(asset, dates) do |_date, _i|
          { close: 100.0, open: 100.0, high: 100.0, low: 100.0, volume: 1 }
        end

        # EURUSD rises from 1.0 to 1.2: EUR strengthens, so USD-priced asset loses value in EUR
        seed_asset_values(fx_pair, dates) do |date, _i|
          offset = (date - first_date).to_i
          fx_close = 1.0 + (offset.to_f * 0.2 / days)
          { close: fx_close, open: fx_close, high: fx_close, low: fx_close, volume: 0 }
        end
      end

      context "with matching source and target currency" do
        it "produces the same result as the default (no-currency-args) call" do
          explicit = described_class.call(asset: asset, source_currency: "USD", target_currency: "USD", today: today)
          default_call = described_class.call(asset: asset, today: today)
          expect(explicit.pluck(:value)).to eq(default_call.pluck(:value))
        end
      end

      context "with differing source and target currency" do
        it "computes percentages from converted closes" do
          native_cells = described_class.call(asset: asset, source_currency: "USD", target_currency: "USD", today: today)
          eur_cells = described_class.call(asset: asset, source_currency: "USD", target_currency: "EUR", today: today)

          native_1y = native_cells.find { |c| c[:label] == "1Y" }
          eur_1y = eur_cells.find { |c| c[:label] == "1Y" }

          # Flat native closes; EURUSD 1Y anchor ≈ 1.057, latest 1.2 → 1.057/1.2 - 1 ≈ −11.9%.
          expect(native_1y[:value]).to be_within(0.5).of(0.0)
          expect(eur_1y[:value]).to be_within(1.0).of(-11.9)
        end
      end
    end

    context "with an asset that stopped trading" do
      before do
        { today - 100 => 80.0, today - 60 => 100.0, today - 20 => 120.0 }.each do |date, close|
          create(:stock_value, asset: asset, date: date, close: close, open: close, high: close, low: close)
        end
      end

      it "marks a window starting on the last bar unavailable" do
        week = described_class.call(asset: asset, today: today).find { |c| c[:label] == "1W" }
        expect(week).to include(available: false, value: nil)
      end

      it "keeps the windows starting before the last bar" do
        cells = described_class.call(asset: asset, today: today).index_by { |c| c[:label] }
        expect(cells["1M"]).to include(available: true, value: be_within(0.001).of(20.0))
        expect(cells["3M"]).to include(available: true, value: be_within(0.001).of(50.0))
      end

      context "with a converted currency" do
        let(:fx_pair) { create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD") }

        before { seed_asset_values(fx_pair, ((today - 120)..today).to_a) }

        it "marks a window starting on the last converted bar unavailable" do
          cells = described_class.call(asset: asset, source_currency: "USD", target_currency: "EUR", today: today)
                                 .index_by { |c| c[:label] }
          expect(cells["1W"]).to include(available: false)
          expect(cells["1M"]).to include(available: true)
        end
      end
    end

    context "with an asset that is no longer quoted" do
      let(:gone) { create(:stock, symbol: "GONE") }

      before do
        travel_to Time.utc(2026, 12, 23, 17)
        closes = { Date.new(2025, 9, 18) => 50.0, Date.new(2025, 12, 31) => 80.0, Date.new(2026, 8, 18) => 100.0, Date.new(2026, 9, 18) => 110.0 }
        seed_asset_values(gone, closes.keys) { |date, _i| { close: closes[date] } }
      end

      def returns(**) = described_class.call(asset: gone, **).select { |cell| cell[:available] }.to_h { |cell| [cell[:label], cell[:value].round(2).to_f] }

      it "counts each period back from its last close" do
        expect(returns).to eq("1W" => 10.0, "1M" => 10.0, "3M" => 37.5, "6M" => 37.5, "YTD" => 37.5, "1Y" => 120.0)
      end

      it "counts from the last close of a company bought out days ago too" do
        travel_to Time.utc(2026, 9, 28, 17)
        takeover = AssetTakeover.new(symbol: "GONE", closed_on: Date.new(2026, 9, 21), cash_per_share: 110.to_d)
        stub_const("AssetTakeover::REGISTRY", { "GONE" => takeover })

        expect(returns).to include("1W" => 10.0, "1M" => 10.0)
      end

      it "has no returns without a single close" do
        stub_const("AssetTakeover::REGISTRY", { "NONE" => AssetTakeover.new(symbol: "NONE", closed_on: Date.new(2026, 9, 21), cash_per_share: 1.to_d) })

        expect(described_class.call(asset: create(:stock, symbol: "NONE"))).to be_nil
      end

      it "names the year it ended in once that is over" do
        travel_to Time.utc(2027, 2, 1, 17)

        expect(described_class.call(asset: gone).to_h { |cell| cell.values_at(:label, :year) }.compact).to eq("YTD" => 2026)
      end
    end

    context "with a converted bar dated after today" do
      let(:fx_pair) { create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD") }

      before do
        seed_asset_values(asset, [today - 10, today + 2]) { { close: 100.0 } }
        rates = { today - 10 => 1.0, today => 1.1, today + 2 => 2.0 }
        seed_asset_values(fx_pair, rates.keys) { |date, _i| { close: rates.fetch(date) } }
      end

      it "prices it at the rate of its own day" do
        cells = described_class.call(asset: asset, source_currency: "USD", target_currency: "EUR", today: today)

        expect(cells.find { |cell| cell[:label] == "1W" }[:value]).to be_within(0.001).of(-50.0)
      end
    end

    context "with a bar exactly on a window's start" do
      def week_return(closes)
        seed_asset_values(asset, closes.keys) { |date, _i| { close: closes.fetch(date) } }
        described_class.call(asset: asset, today: today).find { |c| c[:label] == "1W" }
      end

      it "measures from that bar to a later one" do
        expect(week_return(today - 10 => 100.0, today - 7 => 120.0, today - 1 => 150.0))
          .to include(available: true, value: be_within(0.001).of(25.0))
      end

      it "marks the window unavailable with no later bar" do
        expect(week_return(today - 10 => 100.0, today - 7 => 120.0)).to include(available: false, value: nil)
      end
    end

    context "with a flat price between two bars" do
      before do
        create(:stock_value, asset: asset, date: today - 10, close: 100, open: 100, high: 100, low: 100)
        create(:stock_value, asset: asset, date: today - 1, close: 100, open: 100, high: 100, low: 100)
      end

      it "reports a real 0% return" do
        week = described_class.call(asset: asset, today: today).find { |c| c[:label] == "1W" }
        expect(week).to include(available: true, value: 0.0)
      end
    end

    context "with FX rates that end before the asset's last bar" do
      let(:fx_pair) { create(:foreign_exchange, base_currency: "EUR", quote_currency: "USD") }

      before do
        seed_asset_values(asset, ((today - 60)..today).to_a) { |_date, i| { close: 100.0 + i } }
        seed_asset_values(fx_pair, ((today - 60)..(today - 30)).to_a)
      end

      it "marks windows starting on the last converted bar unavailable" do
        cells = described_class.call(asset: asset, source_currency: "USD", target_currency: "EUR", today: today)
                               .index_by { |c| c[:label] }
        expect(cells["1W"]).to include(available: false)
        expect(cells["1M"]).to include(available: true)
      end
    end

    context "with a new year that has no session yet" do
      before do
        closes = { Date.new(2024, 12, 31) => 80.0, Date.new(2025, 12, 24) => 90.0, Date.new(2025, 12, 31) => 100.0 }
        seed_asset_values(asset, closes.keys) { |date, _i| { close: closes[date] } }
      end

      def year_to_date(today)
        described_class.call(asset: asset, today: today).find { |cell| cell[:label] == "YTD" }
      end

      it "keeps the year of the newest session, for ten days at most", :aggregate_failures do
        expect(year_to_date(Date.new(2026, 1, 2))).to include(available: true, value: 25.0)
        expect(year_to_date(Date.new(2026, 1, 10))).to include(available: true, value: 25.0)
        expect(year_to_date(Date.new(2026, 1, 11))).to include(available: false, value: nil)
      end

      it "counts that year from the last close before it, which no other period starts from" do
        seed_asset_values(asset, [Date.new(2025, 1, 2)]) { { close: 50.0 } }

        expect(year_to_date(Date.new(2026, 1, 2))).to include(from: Date.new(2024, 12, 31), value: 25.0)
      end

      it "names that finished year, and only on the year to date", :aggregate_failures do
        years = ->(today) { described_class.call(asset: asset, today: today).to_h { |cell| cell.values_at(:label, :year) }.compact }

        expect(years.call(Date.new(2025, 12, 31))).to eq({})
        expect(years.call(Date.new(2026, 1, 2))).to eq("YTD" => 2025)
        expect(years.call(Date.new(2026, 1, 11))).to eq({})
      end

      it "names no year once the new one has a session, even days ago", :aggregate_failures do
        seed_asset_values(asset, [Date.new(2026, 1, 5)]) { |_date, _i| { close: 110 } }
        ytd = year_to_date(Date.new(2026, 1, 8))

        expect(ytd[:value]).to be_within(1e-9).of(10)
        expect(ytd[:year]).to be_nil
      end

      it "counts the other periods from today" do
        week = described_class.call(asset: asset, today: Date.new(2026, 1, 2)).find { |cell| cell[:label] == "1W" }

        expect(week[:value]).to be_within(0.001).of(11.111)
      end
    end

    context "with a crypto, which also trades on January 1" do
      let(:asset) { create(:crypto, symbol: "BTC-USD") }

      before do
        closes = { Date.new(2025, 12, 30) => 90.0, Date.new(2025, 12, 31) => 100.0,
                   Date.new(2026, 1, 1) => 110.0, today => 121.0 }
        seed_asset_values(asset, closes.keys) { |date, _i| { close: closes[date] } }
        travel_to(today)
      end

      it "counts YTD from the last close of the year before, like the markets page", :aggregate_failures do
        ytd = described_class.call(asset: asset, today: today).find { |cell| cell[:label] == "YTD" }

        expect(ytd[:value]).to be_within(1e-9).of(21)
        expect(Markets::PeriodService.call(dates: Date.new(2026).all_year).sole.rows.sole.change).to be_within(1e-9).of(ytd[:value])
      end
    end

    context "with a weekend today" do
      let(:today) { Date.new(2026, 5, 24) }

      before do
        seed_asset_values(asset, ((today - 30)..today).reject { |d| d.saturday? || d.sunday? }) do |_date, i|
          { close: 100.0 + i }
        end
      end

      it "keeps 1W available" do
        week = described_class.call(asset: asset, today: today).find { |c| c[:label] == "1W" }
        expect(week).to include(available: true, value: be > 0)
      end
    end

    context "when only one value exists" do
      before do
        create(:stock_value, asset: asset, date: today, close: 100,
                             open: 100, high: 100, low: 100, volume: 1)
      end

      it "returns cells marked unavailable" do
        cells = described_class.call(asset: asset, today: today)
        expect(cells).to all(include(available: false))
      end
    end
  end
end
