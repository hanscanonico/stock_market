# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LevelWithHolding do
  it "takes half a percent a year for the same" do
    level = [95_000, 95_200, 105_000, 105_200].map do |made|
      build_stubbed(:arena_stock_result, starts_on: Date.new(2016, 12, 21), data_through: Date.new(2026, 12, 21),
                                         final_value: made, holding_value: 100_000).level_with_holding?
    end

    expect(level).to eq([false, true, true, false])
  end

  it "asks for less over a few weeks, and for something to compare with" do
    tests = [{ final_value: 104_990 }, { final_value: 104_900 }, { final_value: 104_990, benchmark_return_pct: nil }]
    level = tests.map { |test| build_stubbed(:arena_backtest, :example, **test).level_with_holding? }

    expect(level).to eq([true, false, false])
  end

  it "says which made more beyond that" do
    expect([99_000, 99_600, 100_400, 101_000].map { described_class.compare(it, 100_000, days: 365) })
      .to eq(%i[behind level level ahead])
  end
end
