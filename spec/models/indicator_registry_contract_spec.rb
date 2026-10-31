# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator registry contract" do
  bar = Struct.new(:date, :open, :high, :low, :close, :volume, :adj_close, keyword_init: true)

  history = lambda do |seed, drift: 0.0, vol: 0.02, tail_drop: 0.0, tail_vol: nil|
    rng = Random.new(seed)
    size = 2200
    price = 100.0
    Array.new(size) do |i|
      open = price
      in_tail = i >= size - 300
      spread = in_tail && tail_vol ? tail_vol : vol
      step = drift + rng.rand(-spread..spread)
      step -= tail_drop if i >= size - 100
      price = [price * (1 + step), 1.0].max
      bar.new(date: Date.new(2018, 1, 1) + i, open: open, close: price, adj_close: price,
              high: [open, price].max * (1 + rng.rand(0.0..(spread * 0.6))),
              low: [open, price].min * (1 - rng.rand(0.0..(spread * 0.6))),
              volume: 1_000 + rng.rand(5_000))
    end
  end
  # A driftless walk hides slow settling: seeds lag most on trends, collapses and volatility regime changes.
  histories = [
    history.call(1, drift: 0.0005),
    history.call(2, drift: 0.0015, vol: 0.025),
    history.call(3, drift: 0.001, tail_drop: 0.007),
    history.call(4, drift: 0.003, vol: 0.05),
    history.call(5, drift: 0.001, vol: 0.06, tail_vol: 0.008)
  ]

  periods_for = ->(config) { config.takes_period? ? config.selectable_periods : [nil] }

  it "covers all 48 indicators" do
    expect(IndicatorConfig::REGISTRY.size).to eq(48)
  end

  IndicatorConfig::REGISTRY.each_value do |config|
    describe config.kind.to_s do
      it "returns exactly its declared outputs, aligned with the asset values" do
        rows = histories.first.last(300)

        periods_for.call(config).each do |period|
          result = config.compute(asset_values: rows, period: period)

          expect(result.keys.map(&:to_s)).to match_array(config.outputs.keys)
          expect(result.values.map(&:size).uniq).to eq([rows.size])
        end
      end

      it "returns its declared outputs for an empty history" do
        result = config.compute(asset_values: [], period: periods_for.call(config).first)

        expect(result.keys.map(&:to_s)).to match_array(config.outputs.keys)
        expect(result.values).to all(eq([]))
      end

      it "labels every output in both locales" do
        config.outputs.each_value do |label_key|
          expect(I18n.exists?(label_key, :en)).to be(true), "missing en #{label_key}"
          expect(I18n.exists?(label_key, :fr)).to be(true), "missing fr #{label_key}"
        end
      end

      it "has a value for every alert output at its declared rows" do
        periods_for.call(config).product(histories).each do |period, bars|
          result = config.compute(asset_values: bars.last(config.rows_needed(period: period)), period: period)

          config.alert_outputs.each_key do |name|
            expect(result.fetch(name.to_sym).last).not_to be_nil, "#{name} (period #{period.inspect}) has no latest value"
          end
        end
      end

      next if config.full_window?

      # Measured against the output's typical size: a share of the value itself explodes where a series crosses zero.
      it "settles within 1% of its typical size at its declared rows" do
        periods_for.call(config).product(histories).each do |period, bars|
          full = config.compute(asset_values: bars, period: period)
          short = config.compute(asset_values: bars.last(config.rows_needed(period: period)), period: period)

          config.alert_outputs.each_key do |name|
            expected = full.fetch(name.to_sym)
            scale = expected.last(100).compact.sum(&:abs) / 100.0
            drift = (short.fetch(name.to_sym).last - expected.last).abs

            expect(drift).to be <= (scale * 0.01), "#{name} (period #{period.inspect}) drifts by #{drift} on scale #{scale}"
          end
        end
      end
    end
  end
end
