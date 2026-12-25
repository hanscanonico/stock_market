# frozen_string_literal: true

require "rails_helper"

RSpec.describe CentralBankers do
  { FED: 11, ECB: 4 }.each do |bank, count|
    it "follows one term of the #{bank} on from another", :aggregate_failures do
      terms = described_class.const_get(bank)

      expect(terms.size).to eq(count)
      expect(terms).to all(satisfy { |term| term.from < term.to })
      expect(terms.each_cons(2).to_a).to all(satisfy { |term, following| term.to == following.from })
    end
  end

  it "ends the terms under way where the two banks say they do", :aggregate_failures do
    expect(described_class::FED.last).to have_attributes(name: "Kevin Warsh", from: Date.new(2026, 5, 22), to: Date.new(2030, 5, 22))
    expect(described_class::ECB.last).to have_attributes(name: "Christine Lagarde", from: Date.new(2019, 11, 1), to: Date.new(2027, 2, 8))
  end
end
