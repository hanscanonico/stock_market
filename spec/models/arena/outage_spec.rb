# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Outage do
  let(:first) { Date.new(2026, 7, 9) }

  it "is the longest run of days without a turn, from the first missed to the last", :aggregate_failures do
    outage = described_class.longest_in([first, first + 1, first + 12, first + 13, first + 70, first + 71])

    expect(outage).to have_attributes(from: first + 14, to: first + 69, days: 56)
  end

  it "leaves out a gap of a week or less" do
    expect(described_class.longest_in([first, first + 2, first + 9])).to be_nil
    expect(described_class.longest_in([first, first + 8])).to have_attributes(days: 7)
  end

  it "needs two days" do
    expect([described_class.longest_in([]), described_class.longest_in([first])]).to eq([nil, nil])
  end
end
