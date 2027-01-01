# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Indicator registry contract" do
  IndicatorConfig::REGISTRY.each_value.reject(&:period_free?).each do |config|
    it "starts #{config.kind} on one of its own periods" do
      expect(config.periods).to include(config.default_period)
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
  # At the end of this cut of a steep climb, Parabolic SAR still carries its starting point after 100 rows.
  late_settling = { parabolic_sar: [history.call(42, drift: 0.003, vol: 0.05).first(1891)] }

  periods_for = ->(config) { config.takes_period? ? config.selectable_periods : [nil] }

  crossing_pairs = lambda do |config|
    outputs = config.alert_outputs.keys.map(&:to_sym)
    outputs.combination(2).to_a + (config.paned? ? [] : outputs.map { |output| [:price, output] })
  end

  # Over the last 100 days, how many crossings the declared rows miss or invent, and how many there are.
  crossings_moved = lambda do |config, period, bars|
    figures = ->(rows) { config.compute(asset_values: rows, period: period).merge(price: rows.map(&:close)) }
    crossed = lambda do |series, (first, second), last|
      before, after = [last - 1, last].map { |day| [series[first][day], series[second][day]] }
      (before.first > before.last) != (after.first > after.last) if [*before, *after].all?
    end
    whole = figures.call(bars)

    results = ((bars.size - 100)...bars.size).flat_map do |last|
      short = figures.call(bars[..last].last(config.rows_needed(period: period)))
      crossing_pairs.call(config).map { |pair| [crossed.call(whole, pair, last), crossed.call(short, pair, -1)] }
    end
    [results.count { |expected, found| expected != found }, results.count(&:first)]
  end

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

  it "says what each one shows, in both languages, and points only at guides that exist", :aggregate_failures do
    summaries = IndicatorConfig::REGISTRY.values.map { |config| "#{config.i18n_namespace}.summary" }

    expect(%i[en fr].product(summaries).reject { |locale, key| I18n.exists?(key, locale) }).to be_empty
    expect(IndicatorConfig::REGISTRY.values.filter_map(&:guide) - Article.all.map(&:id)).to be_empty
  end

  IndicatorConfig::REGISTRY.each_value.reject(&:period_free?).each do |config|
    it "colours every period #{config.kind} offers, and no other" do
      expect(config.palette.keys).to match_array(config.periods)
      expect(config.palette.values).to all(match(/\Argb\(\d{1,3}, \d{1,3}, \d{1,3}\)\z/))
    end
  end

  last_values = ->(config, rows) { config.compute(asset_values: rows, period: periods_for.call(config).first).transform_values(&:last) }

  # What stands for a day still in progress is its price, with its high and low or with nothing else.
  read_from = lambda do |config, bars, fields|
    day = bar.new(date: bars.last.date, **bars.last.to_h.slice(*fields))
    last_values.call(config, [*bars[..-2], day]) == last_values.call(config, bars)
  rescue NoMethodError, TypeError, ArgumentError
    false
  end

  # They follow the size of the day's range, always too small before the close (ADR 0032).
  measures_of_the_range = %i[atr mass_index chaikin_volatility elder_ray keltner_channels]

  IndicatorConfig::REGISTRY.each_value do |config|
    it "says what #{config.kind} needs to read a day in progress" do
      days = histories.flat_map { |bars| (0..4).map { |back| bars[..-(back + 1)].last(400) } }
      needs = { "price" => %i[close], "range" => %i[close high low] }
              .find { |_need, fields| days.all? { |bars| read_from.call(config, bars, fields) } }&.first

      expect(config.day_so_far).to eq(measures_of_the_range.include?(config.kind) ? nil : needs)
    end
  end

  # A coin's day before is known by its close alone for ten hours (ADR 0032).
  IndicatorConfig::REGISTRY.each_value.select { |config| config.day_so_far == "price" }.each do |config|
    it "reads #{config.kind} after a day known by its close alone only if it is the same" do
      same = histories.all? do |bars|
        before = bar.new(date: bars[-2].date, close: bars[-2].close)
        last_values.call(config, [*bars[..-3], before, bars.last]) == last_values.call(config, bars)
      rescue NoMethodError, TypeError, ArgumentError
        false
      end
      day = Assets::Value.bar_ending_at(100, on: Date.new(2026, 12, 24), close_before: 99)

      expect(config.readable_from?(day)).to eq(same)
      expect(config.readable_from?(Assets::Value.bar_ending_at(100, on: Date.new(2026, 12, 24)))).to be(true)
    end
  end

  # A series the price always stays on one side of makes a condition that never holds, or always does.
  both_sides = [1, -1]
  IndicatorConfig::REGISTRY.each_value.reject(&:paned?).each do |config|
    it "lets the price pass each line of #{config.kind}, and reads the previous bar only where it has to" do
      period = periods_for.call(config).first
      sides_of = lambda do |output, **options|
        spec = Indicators::IndicatorSpec.new(kind: config.kind, period: period, params: {}, output: output, **options)
        histories.flat_map do |bars|
          spec.series(bars).zip(bars).filter_map { |value, day| (day.close.to_f <=> value) if value }
        end.uniq
      end

      config.alert_outputs.each_key do |output|
        expect(sides_of.call(output, against_price: true)).to include(*both_sides)
        expect(config.around_the_close?(output)).to eq((both_sides - sides_of.call(output)).any?), output
      end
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

      unless config.kind == :vwap # anchored to the first bar shown
        it "computes a window with its earlier bars as inside the whole history" do
          rows = histories.first.last(700)
          settings = [{}, config.params.transform_values { |default| default * 2 }].uniq

          periods_for.call(config).product(settings).each do |period, params|
            whole = config.compute(asset_values: rows, period: period, params: params)
            window = config.compute(asset_values: rows.last(100), warmup_values: rows.first(600), period: period, params: params)

            expect(window).to eq(whole.transform_values { |figures| figures.last(100) })
          end
        end
      end

      it "is #{'not ' unless config.unitless?}the same at eight times the price and four times the volume" do
        rows = histories.first.last(300)
        scaled = rows.map do |row|
          bar.new(**row.to_h, **row.to_h.slice(:open, :high, :low, :close, :adj_close).transform_values { it * 8 }, volume: row.volume * 4)
        end
        figures, others = [rows, scaled].map do |bars|
          config.compute(asset_values: bars, period: periods_for.call(config).first).values.flatten.compact
        end
        drift = figures.zip(others).sum { |one, other| (one - other).abs } / figures.sum(&:abs)

        expect(drift < 0.01).to be(config.unitless?), "drifts by #{drift}"
      end

      it "returns its declared outputs for an empty history" do
        result = config.compute(asset_values: [], period: periods_for.call(config).first)

        expect(result.keys.map(&:to_s)).to match_array(config.outputs.keys)
        expect(result.values).to all(eq([]))
      end

      config.params.each do |setting, default|
        it "computes other figures with twice its #{setting}" do
          rows = histories.first.last(300)
          figures = config.compute(asset_values: rows, params: { setting => default * 2 })

          expect(figures).not_to eq(config.compute(asset_values: rows))
        end
      end

      it "draws only declared outputs, each line in a colour and each bar in an up and a down colour" do
        config.datasets.each do |dataset|
          expect(config.outputs.keys).to include(dataset.output.to_s)
          if dataset.bars?
            expect(dataset.bar_colors.keys).to contain_exactly(:up, :down)
          elsif config.period_free?
            expect(dataset.color).to be_present, "#{dataset.label} needs a color: it has no period to take one from"
          end
        end
      end

      it "renders one dataset per declared line and period, each with its own label" do
        rows = histories.first.last(300)
        periods = config.period_free? ? nil : config.periods
        datasets = Indicators::ChartDatasetsService.call(config: config, asset_values: rows, periods: periods)

        expect(datasets.size).to eq(config.datasets.size * (periods || [nil]).size)
        expect(datasets.pluck(:data).map(&:size).uniq).to eq([rows.size])
        expect(datasets.pluck(:label)).to eq(datasets.pluck(:label).uniq)
        expect(datasets.pluck(:label)).to all(start_with(config.abbr)) unless config.paned?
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
        periods_for.call(config).product(histories + late_settling.fetch(config.kind, [])).each do |period, bars|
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

      # An alert compares two series, so a drift too small to see can still move the day they cross.
      # Elder Ray's bull power, from the high, is never under its bear power, from the low.
      next if crossing_pairs.call(config).empty? || config.kind == :elder_ray

      it "puts 97 in 100 of its crossings, with the price or between its own lines, on the right day" do
        counts = periods_for.call(config).product(histories).map do |period, bars|
          crossings_moved.call(config, period, bars)
        end
        wrong, crossings = counts.transpose.map(&:sum)

        expect(crossings).to be_positive
        expect(wrong).to be <= (crossings * 0.03), "#{wrong} of #{crossings} crossings fall on another day"
      end
    end
  end
end
