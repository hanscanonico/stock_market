# frozen_string_literal: true

require "rails_helper"

RSpec.describe OfficialYearEnds do
  it "holds closes of the last week of a finished year, for symbols we import", :aggregate_failures do
    dates = described_class::CLOSES.values.flat_map(&:keys)

    expect(Asset.all_defined_symbols.pluck(:symbol)).to include(*described_class::CLOSES.keys)
    expect(dates).to all(satisfy { |date| date.month == 12 && date.day >= 24 && date.year < Date.current.year })
  end

  it "has nothing for a symbol whose last sessions are all stored" do
    expect(described_class.for("^GSPC")).to eq({})
  end

  it "completes stored closes with the official ones of the dates asked for, in place of a stored one" do
    stub_const("OfficialYearEnds::CLOSES", "^TEST" => { Date.new(2015, 12, 31) => 125.5, Date.new(2016, 12, 30) => 130.0 })
    stored = { Date.new(2015, 12, 30) => 120.25, Date.new(2015, 12, 31) => 124.0 }

    expect(described_class.complete("^TEST", stored, Date.new(2015, 12, 24)..Date.new(2015, 12, 31)))
      .to eq(Date.new(2015, 12, 30) => 120.25, Date.new(2015, 12, 31) => 125.5)
  end
end
