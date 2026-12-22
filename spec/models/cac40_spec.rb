# frozen_string_literal: true

require "rails_helper"

RSpec.describe Cac40 do
  it "lists 40 stocks we import, all quoted in euros", :aggregate_failures do
    expect(described_class::SYMBOLS.uniq.size).to eq(40)
    expect(Asset.all_defined_symbols.pluck(:symbol)).to include(*described_class::SYMBOLS)
    expect(described_class::SYMBOLS.map { |symbol| Asset.currency_for_symbol(symbol) }.uniq).to eq([{ currency: "EUR" }])
  end
end
