# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChangeSummary do
  it "counts the rises and averages the changes" do
    expect(described_class.of([10.0, -4.0, 0.0])).to eq(described_class.new(total: 3, rise_share: 100 / 3.0, average: 2.0))
  end

  it "has no share and no average without a change" do
    expect(described_class.of([])).to eq(described_class.new(total: 0, rise_share: nil, average: nil))
  end

  it "spreads by the sample standard deviation, and not under two changes", :aggregate_failures do
    expect(described_class.spread([2.0, 4.0, 4.0, 4.0, 5.0, 5.0, 7.0, 9.0])).to be_within(1e-9).of(Math.sqrt(32 / 7.0))
    expect(described_class.spread([3.0])).to be_nil
  end

  describe "#without" do
    let(:all) { described_class.of([10.0, -4.0, 0.0, 2.0]) }

    it "sums up the changes that are not in a part of them" do
      expect(all.without(described_class.of([10.0]))).to eq(described_class.of([-4.0, 0.0, 2.0]))
    end

    it "keeps them all without a part, and none for all of them", :aggregate_failures do
      expect(all.without(described_class.of([]))).to eq(all)
      expect(all.without(all)).to eq(described_class.of([]))
    end
  end
end
