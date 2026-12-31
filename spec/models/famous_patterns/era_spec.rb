# frozen_string_literal: true

require "rails_helper"

RSpec.describe FamousPatterns::Era do
  # Years that rose in 3 of the 4 the rule called up, and in 1 of the 2 it called down.
  let(:era) do
    described_class.new(pattern: ChangeSummary.of([5.0, 10.0, -2.0, 1.0]), others: ChangeSummary.of([-8.0, 3.0]),
                        spreads: [6.0, 2.0])
  end

  it "sets the average of the pattern against that of the others, each group with its own spread", :aggregate_failures do
    expect(era.extra).to be_within(1e-9).of(3.5 - -2.5)
    expect(era.margin).to be_within(1e-9).of(Math.sqrt((36 / 4.0) + (4 / 2.0)))
  end

  it "has no margin while a group has a single change" do
    expect(era.with(spreads: [6.0, nil]).margin).to be_nil
  end

  it "counts the years a yearly rule called right, and those that rose", :aggregate_failures do
    expect(era).to have_attributes(right: 4, rises: 4, total: 6)
  end
end
