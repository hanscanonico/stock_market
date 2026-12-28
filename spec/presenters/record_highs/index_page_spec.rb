# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecordHighs::IndexPage do
  it "finds the latest of the years that had the most records" do
    result = instance_double(Assets::RecordHighsService::Result, counted_from: Date.new(1995, 1, 3), last_date: Date.new(1998, 12, 31),
                                                                 by_year: { 1995 => 77, 1997 => 77, 1998 => 5 })

    expect(described_class::Index.new(name: "S&P 500", symbol: "^GSPC", result: result).most_records).to eq([1997, 77])
  end
end
