# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Rule do
  let(:price_above_average) do
    { "indicator_kind" => "price", "comparator" => "is_above", "compare_kind" => "sma", "compare_period" => "200",
      "compare_output" => "value" }
  end

  describe ".build" do
    it "stores a rule about the price from the indicator's side, and displays it the way it was written" do
      rule = described_class.build(price_above_average)

      aggregate_failures do
        expect(rule).to be_valid
        expect(rule).to have_attributes(indicator_kind: "sma", period: 200, comparator: "is_below", compare_kind: "price")
        expect(rule.displayed).to have_attributes(indicator_kind: "price", comparator: "is_above", compare_kind: "sma",
                                                  compare_period: 200)
      end
    end

    it "reads its own saved config back unchanged" do
      config = described_class.build(price_above_average).to_config

      expect(described_class.build(config).to_config).to eq(config)
    end

    it "drops a threshold left over from before an indicator was picked to compare with" do
      rule = described_class.build("indicator_kind" => "ema", "period" => 20, "output" => "value", "threshold" => "30",
                                   "comparator" => "is_above", "compare_kind" => "price")

      expect(rule).to be_valid
      expect(rule.threshold).to be_nil
    end
  end

  it "becomes the alert of the day it starts to hold, or stops", :aggregate_failures do
    rule = described_class.build(price_above_average)
    crossing = described_class.build(price_above_average.merge("comparator" => "crosses_above"))

    expect(rule.alert_when(starts: true)).to include("indicator_kind" => "sma", "comparator" => "crosses_below", "compare_kind" => "price")
    expect(rule.alert_when(starts: false)).to include("comparator" => "crosses_above")
    expect(crossing.alert_when(starts: true)).to eq(rule.alert_when(starts: true))
  end

  it "refuses an indicator that depends on the whole history" do
    rule = described_class.build("indicator_kind" => "obv", "output" => "value", "comparator" => "is_above",
                                 "threshold" => 0)

    expect(rule).not_to be_valid
    expect(rule.errors[:indicator_kind]).to include(/whole price history/)
  end

  # The replay computes a series once over a year of bars: a value that moved as later bars arrived would let it
  # trade on the future, and one that depended on where the history starts would part it from the live engine.
  describe "the indicators a rule can use" do
    let(:bars) do
      rng = Random.new(7)
      close = 100.0
      Array.new(1_450) do |day|
        open = close
        close *= Math.exp((rng.rand - 0.495) * 0.04)
        Arena::Replay::Market::Bar.new(1, Date.new(2020, 1, 1) + day, close, (1e6 * (0.5 + rng.rand)).round, open,
                                       [open, close].max * (1 + (rng.rand * 0.01)),
                                       [open, close].min * (1 - (rng.rand * 0.01)))
      end
    end

    def series(config, period, output, rows)
      Indicators::IndicatorSpec.new(kind: config.kind, period: period, params: {}, output: output, against_price: true).series(rows)
    end

    described_class.configs.each do |config|
      it "#{config.kind} never reads a later bar, and agrees with the live window" do
        config.workable_periods.to_a.values_at(0, -1).product(config.alert_outputs.keys).uniq.each do |period, output|
          needed = config.rows_needed(period: period)
          whole = series(config, period, output, bars)
          scale = whole.compact.map(&:abs).max
          [needed + 5, needed + 180, needed + 400].each do |day|
            as_seen_then = series(config, period, output, bars.first(day)).last
            live = series(config, period, output, bars.first(day).last(needed)).last

            expect(whole[day - 1]).to be_within(1e-9 * scale).of(as_seen_then), "#{output} changed after day #{day}"
            expect(live).to be_within(0.005 * scale).of(as_seen_then), "#{output} differs from the live window"
          end
        end
      end
    end
  end
end
