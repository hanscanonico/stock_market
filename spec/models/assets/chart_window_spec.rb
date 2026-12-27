# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ChartWindow do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:values) do
    (1..5).map { |i| create(:stock_value, asset: stock, date: i.days.ago, close: 100.0 + i) }
  end

  def load(**params)
    described_class.resolve(params: ActionController::Parameters.new({ symbol: stock.symbol }.merge(params)).permit!)
  end

  describe "result fields" do
    it "assigns asset" do
      expect(load.asset).to eq(stock)
    end

    it "assigns asset_values" do
      expect(load.asset_values.count).to eq(5)
    end

    it "assigns converted_asset_values" do
      expect(load.converted_asset_values).to be_present
    end

    it "reads each asset's bars in one query however often they are asked for, after one for a day they share" do
      other = create(:stock, symbol: "MSFT")
      create(:stock_value, asset: other, date: 1.day.ago)
      window = load(compare_with: other.symbol)

      expect(count_queries do
        [window.asset_values, window.comparison_asset_values].each { |bars| [bars.size, bars.first, bars.any?] }
      end).to eq(3)
    end
  end

  describe "history" do
    it "keeps an early start_date" do
      expect(load(start_date: 3.years.ago.to_date.to_s).start_date).to eq(3.years.ago.to_date)
    end
  end

  describe "comparison" do
    let(:other) { create(:stock, symbol: "MSFT") }

    it "loads comparison_asset" do
      expect(load(compare_with: other.symbol).comparison_asset).to eq(other)
    end

    it "compares with the asset a renamed symbol now stands for" do
      renamed = create(:stock, symbol: "BNY")
      window = load(compare_with: "BK")

      expect(window.comparison_asset).to eq(renamed)
      expect(window.compare_with_symbol).to eq("BNY")
    end

    it "draws the asset alone without a day of the period that both have a price for", :aggregate_failures do
      create(:stock_value, asset: other, date: 9.days.ago)
      window = load(compare_with: other.symbol)

      expect(window.comparison_asset_values).to be_empty
      expect(window.chart_data[:datasets].pluck(:label)).to eq(["Apple Inc."])
    end
  end

  describe "display currency" do
    let(:fx_pair) do
      create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    end

    before do
      (1..5).each do |i|
        create(:stock_value, asset: fx_pair, date: i.days.ago.to_date,
                             close: 2.0, open: 2.0, high: 2.0, low: 2.0)
      end
    end

    it "uses the requested display_currency" do
      expect(load(display_currency: "EUR").display_currency).to eq("EUR")
    end

    it "converts values to the requested currency" do
      load(display_currency: "EUR").converted_asset_values.each do |v|
        original = values.find { |sv| sv.date == v.date }
        expect(v.close).to be_within(0.01).of(original.close / 2.0)
      end
    end

    it "accepts a lower-case request" do
      expect(load(display_currency: "eur").display_currency).to eq("EUR")
    end

    it "lists the asset's currency and the covered targets" do
      expect(load.available_currencies).to eq(%w[EUR USD])
    end

    context "with a currency no pair covers" do
      it "falls back to the asset's currency" do
        expect(load(display_currency: "GBP").display_currency).to eq("USD")
      end
    end

    context "with a comparison asset" do
      let(:other) { create(:stock, symbol: "BNP.PA", currency: "EUR") }

      before { (1..5).each { |i| create(:stock_value, asset: other, date: i.days.ago.to_date, close: 50.0) } }

      it "shows both assets in the requested currency in comparison mode" do
        expect(load(compare_with: other.symbol, display_currency: "EUR", comparison_mode: "1").display_currency)
          .to eq("EUR")
      end

      it "keeps the native currencies outside comparison mode" do
        expect(load(compare_with: other.symbol, display_currency: "EUR").display_currency).to be_nil
      end

      it "keeps the native currencies for a currency no pair covers" do
        expect(load(compare_with: other.symbol, display_currency: "GBP", comparison_mode: "1").display_currency)
          .to be_nil
      end
    end

    context "with an interest rate" do
      let(:rate) { create(:interest_rate, symbol: "^TNX", currency: "USD") }
      let(:in_euros) { { display_currency: "EUR", comparison_mode: "1" } }

      before do
        (1..5).each { |i| create(:stock_value, asset: rate, date: i.days.ago.to_date, open: 4.0, high: 4.0, low: 4.0, close: 4.0) }
        fx_pair.asset_values.find_by!(date: 1.day.ago.to_date).update!(close: 4.0, high: 4.0)
      end

      it "converts the stock and leaves the rate it is compared with in percent", :aggregate_failures do
        window = load(compare_with: rate.symbol, **in_euros)

        expect(window.converted_comparison_values.map(&:close)).to all(eq(4.0))
        expect(window.converted_asset_values.last.close).to eq(values.max_by(&:date).close / 4)
        expect(window.chart_data[:datasets].last[:data]).to all(eq(0.0))
      end

      context "with a stock whose currency has a pair the dollar lacks" do
        let(:french) { create(:stock, symbol: "MC.PA", currency: "EUR") }

        before do
          krone = create(:foreign_exchange, symbol: "EURDKK=X", name: "EUR/DKK", base_currency: "EUR", quote_currency: "DKK")
          [french, krone].each { |asset| create(:stock_value, asset: asset, date: 1.day.ago.to_date) }
        end

        it "keeps that currency next to the rate, which is not converted", :aggregate_failures do
          window = load(symbol: french.symbol, compare_with: rate.symbol, display_currency: "DKK", comparison_mode: "1")

          expect(window.available_currencies).to eq(%w[DKK EUR USD])
          expect(window.display_currency).to eq("DKK")
        end

        it "leaves it out next to a stock in dollars, which is" do
          expect(load(symbol: french.symbol, compare_with: stock.symbol).available_currencies).to eq(%w[EUR USD])
        end
      end

      it "takes no currency on the page of the rate", :aggregate_failures do
        expect(load(symbol: rate.symbol, **in_euros).display_currency).to eq("USD")
        expect(load(symbol: rate.symbol, compare_with: stock.symbol, **in_euros).display_currency).to be_nil
      end
    end

    describe "coverage of the exchange rates" do
      before { allow(Currencies::AvailableTargetsService).to receive(:with_coverage).and_call_original }

      it "is worked out once per window" do
        window = load(display_currency: "EUR")
        window.available_currencies
        window.available_currencies

        expect(Currencies::AvailableTargetsService).to have_received(:with_coverage).once
      end

      it "needs a rate on every day of the asset, and of the one it is compared with", :aggregate_failures do
        other = create(:stock, symbol: "MSFT")
        [60.days.ago, 1.day.ago].each { |day| create(:stock_value, asset: other, date: day) }

        expect(load(symbol: "MSFT").available_currencies).to eq(%w[USD])
        expect(load(compare_with: "MSFT").available_currencies).to eq(%w[USD])
        expect(load(start_date: 30.days.ago.to_date.to_s, compare_with: "MSFT").available_currencies).to eq(%w[EUR USD])
      end

      it "takes the days of a comparison from the bars it reads anyway" do
        create(:stock_value, asset: create(:stock, symbol: "MSFT"), date: 1.day.ago)
        window = load(compare_with: "MSFT")
        window.available_currencies

        expect(count_queries { [window.asset_values, window.comparison_asset_values, window.first_and_last_bars] }).to eq(0)
      end

      it "is checked for a request in another currency" do
        load(display_currency: "EUR").display_currency

        expect(Currencies::AvailableTargetsService).to have_received(:with_coverage)
      end

      [{}, { display_currency: "" }, { display_currency: "usd" }, { compare_with: "MSFT" },
       { compare_with: "MSFT", display_currency: "EUR" },
       { compare_with: "MSFT", display_currency: "", comparison_mode: "1" }].each do |params|
        context "with #{params.inspect}" do
          before { create(:stock, symbol: "MSFT") }

          it "is skipped while the display currency is resolved" do
            load(**params).display_currency

            expect(Currencies::AvailableTargetsService).not_to have_received(:with_coverage)
          end
        end
      end
    end
  end

  describe "currency-conversion caching" do
    let(:fx_pair) do
      create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    end

    # Test env uses a :null_store; swap in a real store so the cache engages.
    let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }

    before do
      fx_pair
      (1..5).each do |i|
        create(:stock_value, asset: fx_pair, date: i.days.ago.to_date,
                             close: 2.0, open: 2.0, high: 2.0, low: 2.0)
      end
      allow(Rails).to receive(:cache).and_return(memory_cache)
      stock.update!(last_synced_at: Time.current)
      allow(Currencies::ConverterService).to receive(:call).and_call_original
    end

    it "converts once across identical loads and replays the cached series" do
      first = load(display_currency: "EUR").converted_asset_values
      second = load(display_currency: "EUR").converted_asset_values

      expect(Currencies::ConverterService).to have_received(:call).once
      expect(second).to eq(first)
    end

    it "keeps a series for each currency, start and end", :aggregate_failures do
      gbp_pair = create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", quote_currency: "USD")
      seed_asset_values(gbp_pair, (1..5).map { |i| i.days.ago.to_date }) { { close: 4.0 } }
      day = 3.days.ago.to_date
      closes = ->(**params) { load(**params).converted_asset_values.to_h { |bar| [bar.date, bar.close.to_f] } }
      in_euros = closes.call(display_currency: "EUR")

      expect(in_euros.size).to eq(5)
      expect(closes.call(display_currency: "GBP")).to eq(in_euros.transform_values { |close| close / 2 })
      expect(closes.call(display_currency: "EUR", start_date: day.to_s)).to eq(in_euros.select { |date, _close| date >= day })
      expect(closes.call(display_currency: "EUR", end_date: day.to_s)).to eq(in_euros.select { |date, _close| date <= day })
    end

    it "keeps the prices of the two assets of a comparison apart" do
      other = create(:stock, symbol: "MSFT", currency: "USD")
      seed_asset_values(other, (1..5).map { |i| i.days.ago.to_date }) { { close: 300.0 } }
      other.update!(last_synced_at: Time.current)
      window = load(compare_with: "MSFT", comparison_mode: "1", display_currency: "EUR")
      window.converted_asset_values

      expect(window.converted_comparison_values.map(&:close).uniq).to eq([150.0])
    end

    context "after the asset is re-synced" do
      it "recomputes the conversion" do
        load(display_currency: "EUR").converted_asset_values
        stock.update!(last_synced_at: 1.hour.from_now)
        load(display_currency: "EUR").converted_asset_values

        expect(Currencies::ConverterService).to have_received(:call).twice
      end
    end

    context "without a rate left by the time it converts" do
      it "returns no price, and converts again once the rates are back" do
        window = load(display_currency: "EUR").tap(&:display_currency)
        rates = fx_pair.asset_values.destroy_all

        expect(window.converted_asset_values).to be_empty

        rates.each { |rate| create(:stock_value, asset: fx_pair, date: rate.date, close: 2.0, open: 2.0, high: 2.0, low: 2.0) }
        expect(load(display_currency: "EUR").converted_asset_values).not_to be_empty
      end
    end

    describe "the currencies on offer" do
      before { allow(Currencies::AvailableTargetsService).to receive(:with_coverage).and_call_original }

      def offered(**) = load(**).available_currencies

      it "are worked out once, until the next sync or a corrected currency", :aggregate_failures do
        2.times { expect(offered).to eq(%w[EUR USD]) }
        expect(Currencies::AvailableTargetsService).to have_received(:with_coverage).once

        stock.update!(last_synced_at: 1.hour.from_now)
        offered
        expect(Currencies::AvailableTargetsService).to have_received(:with_coverage).twice

        stock.update!(currency: "CHF")
        expect(offered).to eq(%w[CHF])
      end

      it "are worked out each time next to an asset never synced" do
        create(:stock_value, asset: create(:stock, symbol: "MSFT"), date: 1.day.ago)
        2.times { offered(compare_with: "MSFT") }

        expect(Currencies::AvailableTargetsService).to have_received(:with_coverage).twice
      end

      context "with a day two months ago, when only pounds had a rate" do
        let(:month_ago) { 30.days.ago.to_date.to_s }

        before do
          pounds = create(:foreign_exchange, symbol: "GBPUSD=X", base_currency: "GBP", quote_currency: "USD")
          others = [create(:stock, symbol: "MSFT"), create(:interest_rate, symbol: "^TNX", currency: "USD")]
          [pounds, *others].each { |asset| create(:stock_value, asset: asset, date: 60.days.ago) }
          others.each do |asset|
            create(:stock_value, asset: asset, date: 1.day.ago)
            asset.update!(last_synced_at: Time.current)
          end
        end

        it "are kept apart for each period", :aggregate_failures do
          expect(offered(symbol: "MSFT")).to eq(%w[USD])
          expect(offered(symbol: "MSFT", start_date: month_ago)).to eq(%w[EUR USD])
          expect(offered(symbol: "MSFT", end_date: month_ago)).to eq(%w[GBP USD])
        end

        it "are kept apart for each comparison, whichever asset comes first", :aggregate_failures do
          expect(offered).to eq(%w[EUR USD])
          expect(offered(compare_with: "MSFT")).to eq(%w[USD])
          expect(offered(compare_with: "^TNX")).to eq(%w[EUR USD])
          expect(offered(symbol: "^TNX", compare_with: "AAPL")).to eq(%w[USD])
        end
      end
    end

    context "when the asset has never been synced" do
      before { stock.update!(last_synced_at: nil) }

      it "bypasses the cache and recomputes every load" do
        load(display_currency: "EUR").converted_asset_values
        load(display_currency: "EUR").converted_asset_values

        expect(Currencies::ConverterService).to have_received(:call).twice
      end
    end
  end

  describe "indicator data" do
    let(:sma) { IndicatorConfig::REGISTRY.fetch(:sma) }
    let(:history) { 60 }
    let!(:values) do
      seed_asset_values(stock, (1..history).map { |i| i.days.ago.to_date }) { |_date, index| { close: 100.0 + index } }
    end
    let(:window) { load(start_date: 20.days.ago.to_date.to_s, end_date: Date.current.to_s) }

    describe "#warmup_values" do
      it "returns the rows before start_date that fill the longest period" do
        warmup = window.warmup_values(sma, periods: [20], resolved_params: {})

        expect(warmup.size).to eq(19)
        expect(warmup.map(&:date)).to all(be < 20.days.ago.to_date)
      end

      it "returns nothing without a start_date" do
        expect(load.warmup_values(sma, periods: [20], resolved_params: {})).to be_empty
      end

      context "with a setting of any size" do
        let(:ichimoku) { IndicatorConfig::REGISTRY.fetch(:ichimoku) }
        let(:huge) { ichimoku.resolve_params("senkou_b" => (10**20).to_s) }

        before { stub_const("IndicatorConfig::MAX_WARMUP_ROWS", 30) }

        it "loads no more rows than the cap" do
          expect(window.warmup_values(ichimoku, periods: nil, resolved_params: huge).size).to eq(30)
        end
      end

      context "with a display currency other than the asset's" do
        let(:fx_pair) { create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD") }
        let(:window) { load(start_date: 20.days.ago.to_date.to_s, end_date: Date.current.to_s, display_currency: "EUR") }

        before do
          seed_asset_values(fx_pair, (1..(history + 10)).map { |i| i.days.ago.to_date }) do
            { close: 2.0, open: 2.0, high: 2.0, low: 2.0 }
          end
        end

        it "loads no more rows than the cap for a setting of any size" do
          stub_const("IndicatorConfig::MAX_WARMUP_ROWS", 30)
          ichimoku = IndicatorConfig::REGISTRY.fetch(:ichimoku)
          huge = ichimoku.resolve_params("senkou_b" => (10**20).to_s)

          expect(window.warmup_values(ichimoku, periods: nil, resolved_params: huge).size).to eq(30)
        end

        it "converts them so the rolling window stays in the display currency" do
          warmup = window.warmup_values(sma, periods: [20], resolved_params: {})

          expect(warmup).not_to be_empty
          warmup.each do |v|
            expect(v.close).to be_within(0.01).of(values.find { |sv| sv.date == v.date }.close / 2.0)
          end
        end

        context "with no rate before the window" do
          before { fx_pair.asset_values.where(date: ...20.days.ago.to_date).delete_all }

          it "returns no row rather than prices in the asset's currency" do
            expect(window.display_currency).to eq("EUR")
            expect(window.warmup_values(sma, periods: [20], resolved_params: {})).to be_empty
          end
        end
      end
    end

    describe "the first visible day of every indicator" do
      let(:window) { load(symbol: create(:stock, symbol: "LONG").symbol, start_date: 60.days.ago.to_date.to_s) }

      before do
        seed_asset_values(window.asset, (0..1200).map { |i| i.days.ago.to_date }) do |_date, i|
          close = 100.0 + (10 * Math.sin(i / 7.0))
          { open: close - 1, close: close, high: close + 2, low: close - 2 }
        end
      end

      def blank_outputs(config, settings = {})
        periods = config.period_free? ? nil : config.periods
        params = config.resolve_params(settings)
        series = config.compute(asset_values: window.asset_values.to_a, period: periods&.max, params: params,
                                warmup_values: window.warmup_values(config, periods: periods, resolved_params: params))
        config.alert_outputs.keys.select { |name| series.fetch(name.to_sym).first.nil? }
      end

      it "has a value, at the longest period too" do
        blanks = IndicatorConfig::REGISTRY.transform_values { |config| blank_outputs(config) }

        expect(blanks.compact_blank).to be_empty
      end

      it "has a value on every Ichimoku line but Chikou, whichever setting is the longest" do
        ichimoku = IndicatorConfig::REGISTRY.fetch(:ichimoku)
        settings = [{ "tenkan" => 100 }, { "kijun" => 60 }, { "senkou_b" => 100 }]

        expect(settings.flat_map { |changed| blank_outputs(ichimoku, changed) }).to be_empty
      end
    end

    describe "#indicator_datasets" do
      it "fills the first visible point from the warmup rows" do
        datasets = window.indicator_datasets(sma, periods: [20], resolved_params: {})

        expect(datasets.find { |d| d[:label] == "SMA 20" }[:data].first).not_to be_nil
      end

      it "returns no datasets without a selected period" do
        expect(window.indicator_datasets(sma, periods: [], resolved_params: {})).to be_empty
      end

      context "with a comparison asset" do
        let(:window) { load(compare_with: create(:stock, symbol: "MSFT").symbol) }

        it "returns no datasets" do
          expect(window.indicator_datasets(sma, periods: [20], resolved_params: {})).to be_empty
        end
      end

      context "with a real cache store" do
        let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }

        before do
          allow(Rails).to receive(:cache).and_return(memory_cache)
          stock.update!(last_synced_at: Time.current)
          allow(Indicators::ChartDatasetsService).to receive(:call).and_call_original
        end

        def datasets = load(start_date: 20.days.ago.to_date.to_s).indicator_datasets(sma, periods: [20], resolved_params: {})

        it "computes once across identical windows and replays the datasets" do
          first = datasets

          expect(datasets).to eq(first)
          expect(Indicators::ChartDatasetsService).to have_received(:call).once
        end

        it "computes again once the code that draws indicators has changed" do
          datasets
          stub_const("Indicators::ChartDatasetsService::CODE", "after a deploy")
          datasets

          expect(Indicators::ChartDatasetsService).to have_received(:call).twice
        end

        it "keeps the datasets of each indicator, period, setting, currency, start and end apart" do
          fx_pair = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
          seed_asset_values(fx_pair, (1..history).map { |i| i.days.ago.to_date }) { { close: 2.0 } }
          read = lambda do |kind: :sma, periods: [20], settings: {}, **params|
            config = IndicatorConfig::REGISTRY.fetch(kind)
            load(start_date: 20.days.ago.to_date.to_s, **params)
              .indicator_datasets(config, periods: periods, resolved_params: config.resolve_params(settings))
          end
          channels = { kind: :keltner_channels, periods: nil }
          charts = [{}, { kind: :ema }, { periods: [50] }, { display_currency: "EUR" }, { start_date: 10.days.ago.to_date.to_s },
                    { end_date: 5.days.ago.to_date.to_s }, channels, { **channels, settings: { "multiplier" => 3 } }]

          expect(charts.map { |chart| read.call(**chart) }.uniq.size).to eq(charts.size)
        end

        it "skips the warmup query on a hit" do
          datasets
          window = load(start_date: 20.days.ago.to_date.to_s)
          allow(window).to receive(:warmup_values).and_call_original
          window.indicator_datasets(sma, periods: [20], resolved_params: {})

          expect(window).not_to have_received(:warmup_values)
        end

        it "reads no exchange-rate dates on a hit" do
          datasets
          allow(Currencies::AvailableTargetsService).to receive(:with_coverage).and_call_original
          query_count = count_queries { datasets }

          expect(Currencies::AvailableTargetsService).not_to have_received(:with_coverage)
          expect(query_count).to eq(1)
        end

        it "recomputes after the asset is re-synced" do
          datasets
          stock.update!(last_synced_at: 1.hour.from_now)
          datasets

          expect(Indicators::ChartDatasetsService).to have_received(:call).twice
        end

        context "with an asset never synced" do
          before { stock.update!(last_synced_at: nil) }

          it "recomputes every time" do
            datasets
            datasets

            expect(Indicators::ChartDatasetsService).to have_received(:call).twice
          end
        end
      end
    end
  end
end
