# frozen_string_literal: true

require "rails_helper"

RSpec.describe Milestones::Spans do
  def years(from, to)
    milestone = Assets::MilestonesService::Milestone.new(level: 1_000, reached_on: Date.iso8601(from), last_below_on: nil)
    described_class.new([milestone], last_date: Date.iso8601(to)).years
  end

  it "names at most five years, each on its January 1", :aggregate_failures do
    expect(years("1997-07-23", "2026-12-31").keys).to eq([2000, 2010, 2020])
    expect(years("2017-11-28", "2026-12-31").keys).to eq([2018, 2020, 2022, 2024, 2026])
    expect(years("2024-01-01", "2026-01-01")).to eq(2025 => 50.1, 2026 => 100.0)
  end

  it "names none inside a single year" do
    expect(years("2024-01-22", "2024-04-22")).to eq({})
  end
end
