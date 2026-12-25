# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::NumberFormat do
  it "writes money with the unit the page gives the currency", :aggregate_failures do
    expect(described_class.money("CAD", decimals: 2..4))
      .to eq(style: "currency", currency: "CAD", symbol: "C$", minimumFractionDigits: 2, maximumFractionDigits: 4)
    expect(described_class.money("ZAR")).to include(symbol: "ZAR", minimumFractionDigits: 2, maximumFractionDigits: 2)
  end
end
