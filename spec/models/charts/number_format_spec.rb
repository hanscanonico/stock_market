# frozen_string_literal: true

require "rails_helper"

RSpec.describe Charts::NumberFormat do
  it "asks for the short symbol where a French browser would write a longer one, as $US", :aggregate_failures do
    expect(described_class.money("USD")).to include(currency: "USD", currencyDisplay: "narrowSymbol")
    expect(described_class.money("CAD")).not_to include(:currencyDisplay)
  end

  it "gives the decimals as a range" do
    expect(described_class.money("EUR", decimals: 2..4))
      .to eq(style: "currency", currency: "EUR", minimumFractionDigits: 2, maximumFractionDigits: 4)
  end
end
