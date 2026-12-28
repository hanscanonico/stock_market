# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::TimeAxis do
  def axis(first, last) = described_class.new(Date.parse(first), Date.parse(last))

  it "places a day by its share of the days", :aggregate_failures do
    year = axis("2025-01-01", "2026-01-01")

    expect(%w[2025-01-01 2025-07-02 2026-01-01].map { |day| year.across(Date.parse(day)) }).to eq([0.0, 49.9, 100.0])
    expect(axis("2025-01-01", "2025-01-01").across(Date.new(2025, 1, 1))).to eq(0.0)
  end

  it "names a few round years, each where it starts", :aggregate_failures do
    names = [%w[1927-01-15 2026-12-15], %w[1993-01-29 2026-12-24], %w[2010-01-15 2026-12-15], %w[2023-01-15 2026-12-15]]
            .map { |first, last| axis(first, last).years.map(&:first) }

    expect(names).to eq([[1940, 1960, 1980, 2000, 2020], [1995, 2000, 2005, 2010, 2015, 2020, 2025], [2015, 2020, 2025],
                         [2024, 2025, 2026]])
    expect(axis("2024-01-01", "2026-01-01").years).to eq([[2025, 50.1], [2026, 100.0]])
  end
end
