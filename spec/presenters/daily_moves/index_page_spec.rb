# frozen_string_literal: true

require "rails_helper"

RSpec.describe DailyMoves::IndexPage do
  def index(totals)
    years = totals.transform_values { |total| { 2 => Assets::DailyMovesService::Count.new(rises: total, falls: 0) } }
    result = Assets::DailyMovesService::Result.new(first_date: Date.new(totals.keys.min, 3, 4), last_date: Date.new(totals.keys.max, 6, 1),
                                                   sessions: 1, sizes: {}, years: years)
    described_class::Index.new(name: "S&P 500", symbol: "^GSPC", result: result)
  end

  it "compares full years only, and names the latest of equals", :aggregate_failures do
    page = index(2019 => 50, 2020 => 9, 2021 => 1, 2022 => 9, 2023 => 1, 2024 => 0)

    expect(page.most(2)).to eq([2022, 9])
    expect(page.fewest(2)).to eq([2023, 1])
    expect(page.usual(2)).to eq(5)
    expect(page.this_year(2)).to eq(0)
  end

  it "has nothing to compare with before a full year", :aggregate_failures do
    page = index(2023 => 4, 2024 => 2)

    expect(page.most(2)).to be_nil
    expect(page.usual(2)).to be_nil
  end
end
