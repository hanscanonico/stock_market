# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketEvents::Chance do
  def chance(changes, ordinary) = described_class.of(changes, ordinary, random: Random.new(1))

  let(:ordinary) { (1..100).to_a }

  it "counts the random groups whose median is at least as high as that of cases above the usual", :aggregate_failures do
    found = chance([100] * 20, ordinary)

    expect(found).to be_higher
    expect(found.share).to eq(0)
    expect(found).to be_rare
  end

  it "counts those at least as low for cases below the usual", :aggregate_failures do
    found = chance([1] * 20, ordinary)

    expect(found).not_to be_higher
    expect(found.share).to eq(0)
  end

  it "finds most groups as far out for cases drawn among ordinary days", :aggregate_failures do
    found = chance(ordinary.sample(20, random: Random.new(2)), ordinary)

    expect(found.share).to be > 2.5
    expect(found).not_to be_rare
  end

  context "with a measure of its own" do
    it "compares that measure of the groups" do
      share_up = ->(values) { values.count(&:positive?) * 100.0 / values.size }
      found = described_class.of([1] * 20, [-1, 1] * 50, random: Random.new(1), measure: share_up)

      expect(found).to have_attributes(higher?: true, share: 0.0)
    end
  end

  describe "the limit of what is called rare" do
    def with_share(share) = described_class.new(1, 0, Array.new(1_000) { |i| i < share * 10 ? 1 : 0 })

    it "calls rare 2.5% of the groups or fewer", :aggregate_failures do
      expect(with_share(2.5)).to have_attributes(share: 2.5, rare?: true)
      expect(with_share(2.6)).to have_attributes(share: 2.6, rare?: false)
    end
  end
end
