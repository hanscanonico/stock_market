# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecordDays::Stock do
  it "names stocks we follow, once each", :aggregate_failures do
    symbols = described_class::ALL.map(&:symbol)

    expect(symbols - Asset.all_defined_symbols.pluck(:symbol)).to be_empty
    expect(symbols).to match_array(symbols.uniq)
    expect(described_class::PRECISE_FROM.keys - symbols).to be_empty
  end

  it "starts Netflix after its split-adjusted price passed ten cents" do
    expect(described_class.find("NFLX").from).to eq(Date.new(2003, 4, 1))
  end
end
