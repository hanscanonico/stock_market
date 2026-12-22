# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChangeSummary do
  it "counts the rises and averages the changes" do
    expect(described_class.of([10.0, -4.0, 0.0])).to eq(described_class.new(total: 3, rise_share: 100 / 3.0, average: 2.0))
  end

  it "has no share and no average without a change" do
    expect(described_class.of([])).to eq(described_class.new(total: 0, rise_share: nil, average: nil))
  end
end
