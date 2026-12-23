# frozen_string_literal: true

require "rails_helper"

RSpec.describe LargestUsEtfs do
  it "lists 100 different funds that we follow, all in dollars", :aggregate_failures do
    funds = SymbolsNames::EtfNames::NAMES.slice(*described_class::SYMBOLS)

    expect(described_class::SYMBOLS.uniq.size).to eq(100)
    expect(funds.size).to eq(100)
    expect(funds.values.pluck(:currency).uniq).to eq(["USD"])
  end

  it "holds the fund that the page explains by its symbol" do
    expect(described_class::SYMBOLS).to include("TQQQ")
  end
end
