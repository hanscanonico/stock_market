# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator registry contract" do
  IndicatorConfig::REGISTRY.each_value.select(&:default_period).each do |config|
    it "offers #{config.kind}'s default period to every plan" do
      expect(config.pro_periods & config.free_periods).to include(config.default_period)
    end
  end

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

  pane_problems = lambda do |settings|
    band, ticks = settings.values_at("band", "yTickValues")
    y_min, y_max = settings.values_at("yMin", "yMax")
    valid_bounds = [y_min, y_max].compact.all?(Numeric)
    valid_band = band.is_a?(Hash) && band.keys.sort == %w[lower upper] && band.values.all?(Numeric)
    valid_ticks = ticks.is_a?(Array) && ticks.any? && ticks.all?(Numeric) && ticks == ticks.uniq.sort
    outside_range = ->(value) { valid_bounds && ((y_min && value < y_min) || (y_max && value > y_max)) }

    {
      "unknown setting" => (settings.keys - %w[type yMin yMax yTickValues band zeroLine]).any?,
      "type must be line or bar" => settings.key?("type") && %w[line bar].exclude?(settings["type"]),
      "zeroLine must be true when set" => settings.key?("zeroLine") && settings["zeroLine"] != true,
      "zeroLine must sit inside the y range" => settings["zeroLine"] == true && outside_range.call(0),
      "yMin and yMax must be numeric" => !valid_bounds,
      "yMin must be below yMax" => valid_bounds && y_min && y_max && y_min >= y_max,
      "yTickValues must be an ascending list of numbers" => settings.key?("yTickValues") && !valid_ticks,
      "yTickValues must sit inside the y range" => valid_ticks && ticks.any?(&outside_range),
      "band must have only a numeric upper and lower" => settings.key?("band") && !valid_band,
      "band upper must exceed lower" => valid_band && band["upper"] <= band["lower"],
      "band must sit inside the y range" => valid_band && band.values.any?(&outside_range),
      "band edges must be listed in yTickValues" => valid_band && valid_ticks && (band.values - ticks).any?
    }.select { |_problem, broken| broken }.keys
  end

  it "covers all 48 indicators" do
    expect(IndicatorConfig::REGISTRY.size).to eq(48)
  end

  IndicatorConfig::REGISTRY.each_value.reject(&:period_free?).each do |config|
    it "colours every period #{config.kind} offers, and no other" do
      expect(config.palette.keys).to match_array(config.pro_periods | config.free_periods)
      expect(config.palette.values).to all(match(/\Argb\(\d{1,3}, \d{1,3}, \d{1,3}\)\z/))
    end
  end

  it "gives a palette only to indicators with periods" do
    expect(IndicatorConfig::REGISTRY.values.select(&:period_free?).select { |c| c.palette.any? }).to be_empty
  end

  it "gives pane settings only to paned indicators" do
    expect(IndicatorConfig::REGISTRY.values.reject(&:paned?).select { |c| c.pane.any? }).to be_empty
  end

  describe "the pane settings check" do
    [
      {},
      { "type" => "bar", "zeroLine" => true },
      { "band" => { "upper" => -20, "lower" => -80 }, "yMin" => -100, "yMax" => 0,
        "yTickValues" => [-100, -80, -50, -20, 0] },
      { "band" => { "upper" => 100, "lower" => -100 }, "yTickValues" => [-200, -100, 0, 100, 200] }
    ].each do |settings|
      it "accepts #{settings}" do
        expect(pane_problems.call(settings)).to be_empty
      end
    end

    {
      "an unknown setting" => [{ "y_min" => 0 }, "unknown setting"],
      "an unknown chart type" => [{ "type" => "pie" }, "type must be line or bar"],
      "a zero line set to false" => [{ "zeroLine" => false }, "zeroLine must be true when set"],
      "a zero line outside the y range" => [{ "zeroLine" => true, "yMin" => 10, "yMax" => 100 },
                                            "zeroLine must sit inside the y range"],
      "a non-numeric bound" => [{ "yMin" => "0" }, "yMin and yMax must be numeric"],
      "an inverted y range" => [{ "yMin" => 100, "yMax" => 0 }, "yMin must be below yMax"],
      "ticks that are not a list" => [{ "yTickValues" => 50 }, "yTickValues must be an ascending list of numbers"],
      "an empty tick list" => [{ "yTickValues" => [] }, "yTickValues must be an ascending list of numbers"],
      "unordered ticks" => [{ "yTickValues" => [50, 0, 100] }, "yTickValues must be an ascending list of numbers"],
      "ticks outside the y range" => [{ "yMin" => 0, "yMax" => 100, "yTickValues" => [0, 150] },
                                      "yTickValues must sit inside the y range"],
      "a band with a missing edge" => [{ "band" => { "upper" => 70 } },
                                       "band must have only a numeric upper and lower"],
      "a band with an extra key" => [{ "band" => { "upper" => 70, "lower" => 30, "middle" => 50 } },
                                     "band must have only a numeric upper and lower"],
      "an inverted band" => [{ "band" => { "upper" => 30, "lower" => 70 } }, "band upper must exceed lower"],
      "a band outside the y range" => [{ "band" => { "upper" => 120, "lower" => 30 }, "yMin" => 0, "yMax" => 100 },
                                       "band must sit inside the y range"],
      "band edges missing from the ticks" => [{ "band" => { "upper" => 70, "lower" => 30 },
                                                "yTickValues" => [0, 50, 100] },
                                              "band edges must be listed in yTickValues"]
    }.each do |description, (settings, problem)|
      it "rejects #{description}" do
        expect(pane_problems.call(settings)).to include(problem)
      end
    end
  end

  IndicatorConfig::REGISTRY.values.select(&:paned?).each do |config|
    it "declares valid pane settings for #{config.kind}" do
      expect(pane_problems.call(config.pane)).to be_empty
    end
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
