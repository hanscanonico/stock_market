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
end
