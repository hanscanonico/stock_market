# frozen_string_literal: true

require "rails_helper"

RSpec.describe Currencies::AvailableTargetsService do
  let(:stock) { create(:stock, currency: "USD") }
  let(:eur_fx) { create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD") }
  let(:gbp_fx) { create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", quote_currency: "USD") }

  def fx_value(asset:, date:, close: 1.1)
    create(:stock_value, asset: asset, date: date, close: close, open: close, high: close + 0.01, low: close - 0.01)
  end

  describe ".with_coverage" do
    let(:start_date) { 5.days.ago.to_date }
    let(:end_date)   { 1.day.ago.to_date }

    let!(:sv1) { create(:stock_value, asset: stock, date: 5.days.ago.to_date, close: 100.0, open: 100.0, high: 101.0, low: 99.0) }
    let!(:sv2) { create(:stock_value, asset: stock, date: 3.days.ago.to_date, close: 102.0, open: 102.0, high: 103.0, low: 101.0) }
    let!(:sv3) { create(:stock_value, asset: stock, date: 1.day.ago.to_date,  close: 104.0, open: 104.0, high: 105.0, low: 103.0) }

    let(:asset_values) { stock.asset_values.by_date_range(start_date, end_date) }

    context "when FX series fully covers all asset dates" do
      before do
        [5, 3, 1].each { |n| fx_value(asset: eur_fx, date: n.days.ago.to_date) }
      end

      it "includes the target currency" do
        result = described_class.with_coverage(
          sources: [{ currency: "USD", dates: asset_values.map(&:date) }]
        )
        expect(result).to include("EUR")
      end
    end

    context "when FX series covers via forward-fill within the window" do
      before do
        # Rate from 6 days ago forward-fills for sv1 (5 days ago) within the 14-day window
        fx_value(asset: eur_fx, date: 6.days.ago.to_date)
        fx_value(asset: eur_fx, date: 3.days.ago.to_date)
        fx_value(asset: eur_fx, date: 1.day.ago.to_date)
      end

      it "includes the target currency" do
        result = described_class.with_coverage(
          sources: [{ currency: "USD", dates: asset_values.map(&:date) }]
        )
        expect(result).to include("EUR")
      end
    end

    context "when FX series has a gap exceeding the forward-fill window" do
      it "excludes the target currency" do
        long_stock = create(:stock, currency: "USD")
        create(:stock_value, asset: long_stock, date: 20.days.ago.to_date, close: 100.0, open: 100.0, high: 101.0, low: 99.0)
        create(:stock_value, asset: long_stock, date: 1.day.ago.to_date,   close: 105.0, open: 105.0, high: 106.0, low: 104.0)
        long_values = long_stock.asset_values.by_date_range(20.days.ago.to_date, 1.day.ago.to_date)

        # FX data only from 1.day.ago — the 20.days.ago date is outside the 14-day window
        fx_value(asset: eur_fx, date: 1.day.ago.to_date)

        result = described_class.with_coverage(
          sources: [{ currency: "USD", dates: long_values.map(&:date) }]
        )
        expect(result).not_to include("EUR")
      end
    end

    context "when FX series starts after asset start date and gap exceeds window" do
      it "excludes the target currency" do
        long_stock = create(:stock, currency: "USD")
        create(:stock_value, asset: long_stock, date: 20.days.ago.to_date, close: 100.0, open: 100.0, high: 101.0, low: 99.0)
        create(:stock_value, asset: long_stock, date: 1.day.ago.to_date,   close: 105.0, open: 105.0, high: 106.0, low: 104.0)
        long_values = long_stock.asset_values.by_date_range(20.days.ago.to_date, 1.day.ago.to_date)

        # FX data starts 2 days ago — cannot cover 20.days.ago (> 14-day window)
        fx_value(asset: eur_fx, date: 2.days.ago.to_date)

        result = described_class.with_coverage(
          sources: [{ currency: "USD", dates: long_values.map(&:date) }]
        )
        expect(result).not_to include("EUR")
      end
    end

    context "when FX series ends before asset end date" do
      it "excludes the target currency" do
        long_stock = create(:stock, currency: "USD")
        create(:stock_value, asset: long_stock, date: 5.days.ago.to_date, close: 100.0, open: 100.0, high: 101.0, low: 99.0)
        create(:stock_value, asset: long_stock, date: 1.day.ago.to_date,  close: 105.0, open: 105.0, high: 106.0, low: 104.0)
        long_values = long_stock.asset_values.by_date_range(5.days.ago.to_date, 1.day.ago.to_date)

        # FX data ends 20 days ago — cannot cover any asset date
        fx_value(asset: eur_fx, date: 20.days.ago.to_date)

        result = described_class.with_coverage(
          sources: [{ currency: "USD", dates: long_values.map(&:date) }]
        )
        expect(result).not_to include("EUR")
      end
    end

    context "with a hole in the FX rates" do
      def covered?(bars:, rates:)
        first_day = Date.new(2026, 1, 1)
        rates.each { |day| fx_value(asset: eur_fx, date: first_day + day) }
        values = bars.map { |day| create(:stock_value, asset: stock, date: first_day + day) }

        described_class.with_coverage(
          sources: [{ currency: "USD", dates: values.map(&:date) }]
        ).include?("EUR")
      end

      it("carries a rate forward 14 days") { expect(covered?(bars: [0, 14], rates: [0, 30])).to be(true) }
      it("carries it no further") { expect(covered?(bars: [0, 15, 16], rates: [0, 16])).to be(false) }
      it("resumes on the next rate") { expect(covered?(bars: [0, 30, 44], rates: [0, 30])).to be(true) }
      it("ends after the last rate") { expect(covered?(bars: [0, 30, 45], rates: [0, 30])).to be(false) }
      it("starts from a rate before the first bar") { expect(covered?(bars: [0, 1], rates: [-14, 1])).to be(true) }
      it("ends 14 days after that rate too") { expect(covered?(bars: [0, 5], rates: [-10, 20])).to be(false) }
      it("needs one within 14 days of it") { expect(covered?(bars: [0, 1], rates: [-15, 1])).to be(false) }
      it("reads the bars in any order") { expect(covered?(bars: [20, 0], rates: [-30, 20])).to be(false) }
      it("ignores a hole without a bar in it") { expect(covered?(bars: [0, 14, 60], rates: [0, 60])).to be(true) }

      it "checks every hole" do
        expect(covered?(bars: [0, 30, 50, 90], rates: [0, 30, 60, 90])).to be(false)
      end

      it "leaves another pair's rates out of it" do
        [1, 16].each { |day| fx_value(asset: gbp_fx, date: Date.new(2026, 1, day), close: 1.27) }

        expect(covered?(bars: [0, 20], rates: [0, 30])).to be(false)
      end
    end

    context "when no FX pair exists for the target" do
      it "excludes the target currency" do
        result = described_class.with_coverage(
          sources: [{ currency: "USD", dates: asset_values.map(&:date) }]
        )
        expect(result).not_to include("EUR")
      end
    end

    context "with multiple sources (intersection)" do
      let(:eur_stock) { create(:stock, currency: "EUR") }
      let!(:eur_sv) do
        create(:stock_value, asset: eur_stock, date: 1.day.ago.to_date, close: 50.0, open: 50.0, high: 51.0, low: 49.0)
      end
      let(:eur_values) { eur_stock.asset_values.by_date_range(1.day.ago.to_date, 1.day.ago.to_date) }

      before do
        fx_value(asset: eur_fx, date: 5.days.ago.to_date)
        fx_value(asset: eur_fx, date: 1.day.ago.to_date)
        fx_value(asset: gbp_fx, date: 5.days.ago.to_date, close: 1.27)
        fx_value(asset: gbp_fx, date: 1.day.ago.to_date,  close: 1.27)
      end

      it "returns only currencies that cover all sources" do
        result = described_class.with_coverage(
          sources: [
            { currency: "USD", dates: asset_values.map(&:date) },
            { currency: "EUR", dates: eur_values.map(&:date) }
          ]
        )
        # USD can reach EUR (via EURUSD) and GBP (via GBPUSD)
        # EUR can reach USD (via EURUSD), but no EUR-GBP pair exists
        expect(result).to include("USD")
        expect(result).not_to include("GBP")
      end
    end

    context "without any price" do
      it "includes the target since coverage is vacuously true" do
        eur_fx
        empty_values = stock.asset_values.by_date_range(1.year.from_now.to_date, 2.years.from_now.to_date)
        result = described_class.with_coverage(
          sources: [{ currency: "USD", dates: empty_values.map(&:date) }]
        )
        expect(result).to include("EUR")
      end
    end

    context "when sources list is empty" do
      it "returns an empty array" do
        expect(described_class.with_coverage(sources: [])).to eq([])
      end
    end

    it "always includes the source currency itself" do
      result = described_class.with_coverage(
        sources: [{ currency: "USD", dates: asset_values.map(&:date) }]
      )
      expect(result).to include("USD")
    end

    context "N+1 queries" do
      before do
        [5, 3, 1].each do |n|
          fx_value(asset: eur_fx, date: n.days.ago.to_date)
          fx_value(asset: gbp_fx, date: n.days.ago.to_date, close: 1.27)
        end
      end

      it "does not fire a separate SELECT assets.* query per FX pair during coverage checks" do
        reverse_lookups = []
        subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
          if payload[:sql].include?('SELECT "assets".* FROM "assets" WHERE "assets"."assetable_id"')
            reverse_lookups << payload[:sql]
          end
        end
        begin
          described_class.with_coverage(sources: [{ currency: "USD", dates: asset_values.map(&:date) }])
        ensure
          ActiveSupport::Notifications.unsubscribe(subscriber)
        end
        expect(reverse_lookups).to be_empty
      end
    end

    it "returns a sorted array" do
      fx_value(asset: eur_fx, date: 5.days.ago.to_date)
      fx_value(asset: eur_fx, date: 1.day.ago.to_date)
      result = described_class.with_coverage(
        sources: [{ currency: "USD", dates: asset_values.map(&:date) }]
      )
      expect(result).to eq(result.sort)
    end
  end
end
