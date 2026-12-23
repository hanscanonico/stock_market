# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PricedDay do
  it "steps back a day for a run dated before November 23, 2026" do
    expect(described_class.for(Date.new(2026, 11, 22))).to eq(Date.new(2026, 11, 21))
  end

  it "keeps the date of a later run" do
    expect(described_class.for(Date.new(2026, 11, 23))).to eq(Date.new(2026, 11, 23))
  end
end
