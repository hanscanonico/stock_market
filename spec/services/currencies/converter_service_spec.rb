# frozen_string_literal: true

require "rails_helper"

RSpec.describe Currencies::ConverterService do
  let(:stock)   { create(:stock, currency: "USD") }
  let(:fx_pair) { create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD") }

  let!(:sv1) { create(:stock_value, asset: stock, date: 3.days.ago.to_date, open: 98.0,  high: 102.0, low: 97.0,  close: 100.0) }
  let!(:sv2) { create(:stock_value, asset: stock, date: 2.days.ago.to_date, open: 108.0, high: 112.0, low: 107.0, close: 110.0) }
  let!(:sv3) { create(:stock_value, asset: stock, date: 1.day.ago.to_date,  open: 118.0, high: 122.0, low: 117.0, close: 120.0) }

  let(:asset_values) { stock.asset_values.by_date_range(3.days.ago.to_date, Date.current) }

  describe ".call" do
    context "when source and target currencies are the same" do
      it "returns the original asset_values unchanged" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "USD",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result).to eq(asset_values.to_a)
      end
    end

    context "with an inverse FX pair (USD→EUR via EURUSD=X, base=EUR, quote=USD)" do
      before do
        create(:stock_value, asset: fx_pair, date: 3.days.ago.to_date, close: 1.1, open: 1.09, high: 1.11, low: 1.08)
        create(:stock_value, asset: fx_pair, date: 2.days.ago.to_date, close: 1.2, open: 1.19, high: 1.21, low: 1.18)
        create(:stock_value, asset: fx_pair, date: 1.day.ago.to_date,  close: 1.0, open: 0.99, high: 1.01, low: 0.98)
      end

      it "converts close prices by dividing by the FX rate" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result.map(&:close)).to contain_exactly(
          be_within(0.001).of(100.0 / 1.1),
          be_within(0.001).of(110.0 / 1.2),
          be_within(0.001).of(120.0 / 1.0)
        )
      end

      it "also converts open, high, low" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        first = result.first
        expect(first.open).to  be_within(0.001).of(98.0  / 1.1)
        expect(first.high).to  be_within(0.001).of(102.0 / 1.1)
        expect(first.low).to   be_within(0.001).of(97.0  / 1.1)
      end

      it "preserves original dates and volume" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result.map(&:date)).to eq(asset_values.map(&:date))
        expect(result.map(&:volume)).to eq(asset_values.map(&:volume))
      end

      it "returns ConvertedValue structs" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result.first).to be_a(Currencies::ConverterService::ConvertedValue)
      end
    end

    context "with a direct FX pair (USD→JPY via USDJPY=X, base=USD, quote=JPY)" do
      let(:jpy_pair) { create(:foreign_exchange, symbol: "USDJPY=X", base_currency: "USD", quote_currency: "JPY") }

      before do
        create(:stock_value, asset: jpy_pair, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
        create(:stock_value, asset: jpy_pair, date: 2.days.ago.to_date, close: 152.0, open: 151.0, high: 153.0, low: 150.0)
        create(:stock_value, asset: jpy_pair, date: 1.day.ago.to_date,  close: 148.0, open: 147.0, high: 149.0, low: 146.0)
      end

      it "converts close prices by multiplying by the FX rate" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "JPY",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result.first.close).to be_within(0.01).of(100.0 * 150.0)
        expect(result.second.close).to be_within(0.01).of(110.0 * 152.0)
        expect(result.last.close).to be_within(0.01).of(120.0 * 148.0)
      end
    end

    context "when FX data has date gaps (forward fill)" do
      before do
        # Only rate from 4 days ago — should be used for all 3 asset dates
        create(:stock_value, asset: fx_pair, date: 4.days.ago.to_date, close: 1.1, open: 1.09, high: 1.11, low: 1.08)
      end

      it "forward-fills the most recent available rate for missing dates" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result.first.close).to be_within(0.001).of(100.0 / 1.1)
        expect(result.last.close).to  be_within(0.001).of(120.0 / 1.1)
      end
    end

    context "when no FX pair exists for the conversion" do
      it "returns the original asset_values unchanged" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "ZZZ",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result).to eq(asset_values.to_a)
      end
    end

    context "when FX pair exists but has no data" do
      before { create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", quote_currency: "USD") }

      it "returns the original asset_values unchanged" do
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "GBP",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result).to eq(asset_values.to_a)
      end
    end

    context "when no FX rate is available for some asset dates (older than the FX series)" do
      before do
        # forward_fill_rate only walks backward, so this rate is unreachable from sv1/sv2 (3 and 2 days ago).
        create(:stock_value, asset: fx_pair, date: 1.day.ago.to_date, close: 1.1, open: 1.09, high: 1.11, low: 1.08)
      end

      it "drops rows without FX coverage and returns only the covered row" do
        allow(Rails.logger).to receive(:warn)
        result = described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(result.size).to eq(1)
        expect(result.first.date).to eq(1.day.ago.to_date)
      end

      it "logs a warning with dropped count and first converted date" do
        allow(Rails.logger).to receive(:warn)
        described_class.call(
          asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
          start_date: 3.days.ago.to_date, end_date: Date.current
        )
        expect(Rails.logger).to have_received(:warn).with(
          /dropped 2 rows.*starts at #{1.day.ago.to_date}/
        )
      end
    end
  end

  describe "N+1 queries" do
    def assert_no_asset_reverse_lookups(&block)
      reverse_lookups = []
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        if payload[:sql].match?(/SELECT "assets"\.\* FROM "assets" WHERE "assets"\."assetable_id"/)
          reverse_lookups << payload[:sql]
        end
      end
      begin
        block.call
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end
      expect(reverse_lookups).to be_empty
    end

    context "with an inverse FX pair (USD→EUR)" do
      before do
        create(:stock_value, asset: fx_pair, date: 3.days.ago.to_date, close: 1.1, open: 1.09, high: 1.11, low: 1.08)
        create(:stock_value, asset: fx_pair, date: 2.days.ago.to_date, close: 1.2, open: 1.19, high: 1.21, low: 1.18)
        create(:stock_value, asset: fx_pair, date: 1.day.ago.to_date,  close: 1.0, open: 0.99, high: 1.01, low: 0.98)
      end

      it "does not fire a separate SELECT assets.* query to load the FX pair's asset" do
        assert_no_asset_reverse_lookups do
          described_class.call(
            asset_values: asset_values, source_currency: "USD", target_currency: "EUR",
            start_date: 3.days.ago.to_date, end_date: Date.current
          )
        end
      end
    end

    context "with a direct FX pair (USD→JPY)" do
      let(:jpy_pair) { create(:foreign_exchange, symbol: "USDJPY=X", base_currency: "USD", quote_currency: "JPY") }

      before do
        create(:stock_value, asset: jpy_pair, date: 3.days.ago.to_date, close: 150.0, open: 149.0, high: 151.0, low: 148.0)
        create(:stock_value, asset: jpy_pair, date: 2.days.ago.to_date, close: 152.0, open: 151.0, high: 153.0, low: 150.0)
        create(:stock_value, asset: jpy_pair, date: 1.day.ago.to_date,  close: 148.0, open: 147.0, high: 149.0, low: 146.0)
      end

      it "does not fire a separate SELECT assets.* query to load the FX pair's asset" do
        assert_no_asset_reverse_lookups do
          described_class.call(
            asset_values: asset_values, source_currency: "USD", target_currency: "JPY",
            start_date: 3.days.ago.to_date, end_date: Date.current
          )
        end
      end
    end
  end

  describe ".spot_rate" do
    context "when from and to are the same" do
      it "returns 1.0" do
        expect(described_class.spot_rate(from: "USD", to: "USD")).to eq(1.0)
      end
    end

    context "with a direct pair (base=EUR, quote=USD)" do
      before do
        create(:stock_value, asset: fx_pair, date: Date.current, close: 1.08, open: 1.07, high: 1.09, low: 1.07)
      end

      it "returns the current price for EUR→USD" do
        expect(described_class.spot_rate(from: "EUR", to: "USD")).to be_within(0.001).of(1.08)
      end

      it "returns the inverse for USD→EUR" do
        expect(described_class.spot_rate(from: "USD", to: "EUR")).to be_within(0.001).of(1.0 / 1.08)
      end
    end

    context "with both pair directions stored" do
      let(:usd_eur) { create(:foreign_exchange, symbol: "USDEUR=X", base_currency: "USD", quote_currency: "EUR") }

      before do
        create(:stock_value, asset: fx_pair, date: Date.current, close: 1.08, open: 1.07, high: 1.09, low: 1.07)
        create(:stock_value, asset: usd_eur, date: Date.current, close: 0.5, open: 0.5, high: 0.5, low: 0.5)
      end

      it "prefers the pair quoted in the source currency" do
        expect(described_class.spot_rate(from: "EUR", to: "USD")).to be_within(0.001).of(1.0 / 0.5)
      end

      it "falls back to the other pair if the preferred one has no price" do
        usd_eur.asset_values.delete_all
        usd_eur.update!(current_price: nil)

        expect(described_class.spot_rate(from: "EUR", to: "USD")).to be_within(0.001).of(1.08)
      end
    end

    context "when no FX pair exists" do
      it "returns nil and logs a warning" do
        allow(Rails.logger).to receive(:warn)
        expect(described_class.spot_rate(from: "USD", to: "ZZZ")).to be_nil
        expect(Rails.logger).to have_received(:warn).with(/no FX rate for USD->ZZZ/)
      end
    end
  end

  describe ".rates_to" do
    let(:today) { Date.current }

    before do
      create(:stock_value, asset: fx_pair, date: today - 10, close: 1.20, open: 1.2, high: 1.2, low: 1.2)
      create(:stock_value, asset: fx_pair, date: today - 5, close: 1.10, open: 1.1, high: 1.1, low: 1.1)
      create(:stock_value, asset: fx_pair, date: today, close: 1.08, open: 1.07, high: 1.09, low: 1.07)
    end

    it "returns a hash with 1.0 for the target currency" do
      rates = described_class.rates_to("USD", %w[USD EUR], on: today)
      expect(rates["USD"]).to eq(1.0)
    end

    it "returns the rate of the newest bar on the date" do
      rates = described_class.rates_to("USD", %w[USD EUR], on: today)
      expect(rates["EUR"]).to be_within(0.001).of(1.08)
    end

    it "agrees with the spot rate on the newest bar date, as the live Arena reads it" do
      %w[EUR USD].each do |from|
        expect(described_class.rates_to("EUR", [from], on: today)[from])
          .to eq(described_class.spot_rate(from: from, to: "EUR"))
      end
    end

    it "carries the last earlier bar forward to a date without one" do
      rates = described_class.rates_to("USD", %w[EUR], on: today - 3)
      expect(rates["EUR"]).to be_within(0.001).of(1.10)
    end

    it "inverts a pair based in the target currency" do
      rates = described_class.rates_to("EUR", %w[USD], on: today - 10)
      expect(rates["USD"]).to be_within(0.001).of(1 / 1.20)
    end

    context "with a pair quoted in the source currency that had no bar yet on the date" do
      let(:usd_eur) { create(:foreign_exchange, symbol: "USDEUR=X", base_currency: "USD", quote_currency: "EUR") }

      before { create(:stock_value, asset: usd_eur, date: today, close: 0.5, open: 0.5, high: 0.5, low: 0.5) }

      it "falls back to the other pair" do
        rates = described_class.rates_to("USD", %w[EUR], on: today - 5)
        expect(rates["EUR"]).to be_within(0.001).of(1.10)
      end
    end

    context "with a date before the pair's first bar" do
      it "returns nil for that currency and logs a warning" do
        allow(Rails.logger).to receive(:warn)
        rates = described_class.rates_to("USD", %w[EUR], on: today - 11)
        expect(rates["EUR"]).to be_nil
        expect(Rails.logger).to have_received(:warn).with(/no FX rate for EUR->USD on #{today - 11}/)
      end
    end

    context "when one currency has no FX pair" do
      it "returns nil for the unresolvable currency" do
        allow(Rails.logger).to receive(:warn)
        rates = described_class.rates_to("USD", %w[USD ZZZ], on: today)
        expect(rates["ZZZ"]).to be_nil
      end
    end
  end
end
