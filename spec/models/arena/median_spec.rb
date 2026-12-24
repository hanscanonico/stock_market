# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Median do
  it "is the middle value, or halfway between the two middle ones", :aggregate_failures do
    expect(described_class.of([9.0, 1.0, 2.0])).to eq(2.0)
    expect(described_class.of([4.0, 1.0, 2.0, 9.0])).to eq(3.0)
    expect(described_class.of([])).to be_nil
  end

  it "keeps the half between two whole numbers" do
    expect(described_class.of([4, 3])).to eq(3.5)
  end
end
