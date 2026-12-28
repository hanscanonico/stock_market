# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Setting do
  def settings(key) = described_class.all_in(Arena::RuleTemplate.find(key).config).map { |setting| setting.to_h.values }

  def rule(**fields) = { "indicator_kind" => "rsi", "period" => 14, "comparator" => "is_below", **fields.stringify_keys }

  it "finds each number of the rules once, on either side of a comparison", :aggregate_failures do
    expect(settings("golden_cross")).to eq([["sma", "period", 50], ["sma", "period", 200]])
    expect(settings("rsi_30_70")).to eq([["rsi", "period", 14], ["rsi", "buy_level", 30], ["rsi", "sell_level", 70]])
  end

  it "leaves out the periods that an indicator doesn't let one choose" do
    expect(settings("macd_crossover")).to be_empty
  end

  it "moves a period everywhere the rules use it, and nothing else" do
    config = { "top_n" => 14, "buy" => [rule(threshold: 14)], "sell" => [rule(threshold: 70)] }
    period = described_class.new(indicator: "rsi", field: "period", value: 14)

    expect(period.move_in(config, -20)).to eq(
      "top_n" => 14, "buy" => [rule(threshold: 14, period: 11)], "sell" => [rule(threshold: 70, period: 11)]
    )
  end

  it "moves a level on its own side only" do
    config = { "buy" => [rule(threshold: 50)], "sell" => [rule(threshold: 50)] }

    expect(described_class.new(indicator: "rsi", field: "sell_level", value: 50).move_in(config, 20))
      .to eq("buy" => [rule(threshold: 50)], "sell" => [rule(threshold: 60)])
  end

  it "keeps an average of another length as it is" do
    config = Arena::RuleTemplate.find("golden_cross").config
    moved = described_class.new(indicator: "sma", field: "period", value: 200).move_in(config, 10)

    expect(moved["buy"].first).to include("period" => 50, "compare_period" => 220)
  end

  it "finds the levels as they are written and the exit limits, without the ones that cannot move", :aggregate_failures do
    config = { "buy" => [rule(threshold: 30.0), rule(indicator_kind: "macd", period: 26, threshold: 0.0)],
               "sell" => [rule(indicator_kind: "sma", period: 20, compare_kind: "price")], "stop_loss" => 7.5 }

    expect(described_class.all_in(config).map { |setting| setting.to_h.values })
      .to eq([["rsi", "period", 14], ["sma", "period", 20], ["rsi", "buy_level", 30], [nil, "stop_loss", 7.5]])
    expect(described_class.new(indicator: nil, field: "stop_loss", value: 7.5).move_in(config, 20))
      .to eq(config.merge("stop_loss" => 9))
  end

  it "moves a level to a whole number, a short period by whole days and a small level by a fraction", :aggregate_failures do
    steps = Arena::SettingResult::STEPS
    period = described_class.new(indicator: "stochastic", field: "period", value: 5)
    level = described_class.new(indicator: "cmf", field: "buy_level", value: -0.05)

    expect(steps.map { |step| described_class.new(indicator: "rsi", field: "buy_level", value: 35).moved(step) })
      .to eq([28, 32, 39, 42]) # as the stored results of the public study
    expect(steps.map { |step| period.moved(step) }).to eq([3, 4, 6, 7])
    expect(steps.map { |step| level.moved(step) }).to eq([-0.04, -0.045, -0.055, -0.06])
  end

  it "leaves out a step past the end of the indicator's scale or of what a period or a limit may be", :aggregate_failures do
    { ["rsi", "sell_level", 90] => [-20, -10, 10], ["williams_r", "buy_level", -90] => [-20, -10, 10],
      ["cci", "sell_level", 200] => [-20, -10, 10, 20], ["rsi", "period", 2] => [10, 20],
      ["sma", "period", 230] => [-20, -10], [nil, "trailing_stop", 80] => [-20, -10, 10],
      [nil, "stop_loss", 1] => [10, 20] }.each do |(indicator, field, value), steps|
      expect(described_class.new(indicator: indicator, field: field, value: value).steps_in({})).to eq(steps)
    end
  end

  context "with a rotation" do
    def rotation(**fields)
      chosen = { symbols: %w[XLE XLF XLK XLU], top_n: 2, months: 6, refuge: "cash", **fields }
      Arena::StrategyRegistry.config_for("rotation", chosen.deep_stringify_keys)
    end

    # { number => what it is moved to }
    def versions(config)
      described_class.versions_in(config).group_by { |setting, _step| setting.field }
                     .transform_values { |moves| moves.map { |setting, step| setting.move_in(config, step)[setting.field] } }
    end

    it "moves the assets it holds and the months it compares, by one or two", :aggregate_failures do
      expect(versions(rotation(months: 1))).to eq("top_n" => [1, 3, 4], "months" => [2, 3])
      expect(versions(rotation(months: 7))).to include("months" => [5, 6, 8, 9])
      expect(versions(rotation(months: 12))).to include("months" => [10, 11])
    end

    it "changes nothing else" do
      months = described_class.new(indicator: nil, field: "months", value: 6)

      expect(months.move_in(rotation, -20)).to eq(rotation(months: 4))
    end

    it "never holds the whole list without a refuge, as that would be no choice", :aggregate_failures do
      expect(versions(rotation(refuge: nil))).to include("top_n" => [1, 3])
      expect(versions(rotation(symbols: %w[SPY], top_n: 1)).keys).to eq(["months"])
    end
  end

  it "has nothing to move in a mix, nor in the settings of the strategies that rank a whole market", :aggregate_failures do
    expect(described_class.versions_in(mix_config("year", "VTI" => 60, "BND" => 40))).to be_empty
    expect(described_class.versions_in("top_n" => 5, "lookback" => 20)).to be_empty
  end

  it "changes every number of the ready-made strategies at every step", :aggregate_failures do
    Arena::RuleTemplate.all.flat_map { |template| described_class.all_in(template.config) }.uniq.each do |setting|
      moved = Arena::SettingResult::STEPS.map { |step| setting.moved(step) }
      expect(setting.value).to be_an(Integer) # as stored
      expect([*moved, setting.value].uniq.size).to eq(moved.size + 1), "#{setting} doesn't move at each step"
    end
  end
end
