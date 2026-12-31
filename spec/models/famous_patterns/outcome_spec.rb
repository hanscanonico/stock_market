# frozen_string_literal: true

require "rails_helper"

RSpec.describe FamousPatterns::Outcome do
  let(:pattern) { FamousPatterns::ALL.find { it.key == :mondays } }

  # Mondays fall by +extra+ more than the other days, with changes that spread by +spread+.
  def era(extra, spread: 1.0, days: 1_000, others: 4_000)
    FamousPatterns::Era.new(pattern: ChangeSummary.new(total: days, rise_share: 50.0, average: extra),
                            others: ChangeSummary.new(total: others, rise_share: 50.0, average: 0.0), spreads: [spread, spread])
  end

  def outcome(before, since) = described_class.new(pattern: pattern, before: era(before), since: era(since))

  it "keeps what is left on the pattern's side, in whole percent of the extra before", :aggregate_failures do
    expect(outcome(-0.2, -0.05).share_left).to eq(25)
    expect(outcome(-0.2, 0.05).share_left).to eq(-25)
    expect(outcome(-0.2, -0.3).share_left).to eq(150)
  end

  it "has no share or verdict without an extra on the pattern's side before", :aggregate_failures do
    expect(outcome(0.1, -0.1)).to have_attributes(share_left: nil, verdict: nil)
    expect(outcome(0.0, -0.1).share_left).to be_nil
  end

  it "says gone under a quarter, weaker up to three quarters, still there above", :aggregate_failures do
    expect(outcome(-1.0, -0.244).verdict).to eq(:gone)
    expect(outcome(-1.0, -0.245).verdict).to eq(:weaker)
    expect(outcome(-1.0, -0.754).verdict).to eq(:weaker)
    expect(outcome(-1.0, -0.755).verdict).to eq(:still_there)
    expect(outcome(-1.0, 0.5).verdict).to eq(:gone)
  end

  it "is near a limit within a few points of it", :aggregate_failures do
    expect(outcome(-1.0, -0.7516)).to have_attributes(share_left: 75, verdict: :weaker, near_limit: 75)
    expect(outcome(-1.0, -0.78)).to have_attributes(verdict: :still_there, near_limit: 75)
    expect(outcome(-1.0, -0.22).near_limit).to eq(25)
    expect(outcome(-1.0, -0.214).near_limit).to be_nil
    expect(outcome(0.1, -0.1).near_limit).to be_nil
  end

  context "with what is left measured against chance" do
    # Two standard errors of the gap between 1,000 days and 4,000 others whose changes spread by 1 point.
    let(:limit) { 2 * Math.sqrt((1 / 1_000.0) + (1 / 4_000.0)) }

    it "beats it past two standard errors on the pattern's side only", :aggregate_failures do
      expect(outcome(-1.0, -limit - 0.001).beats_chance?).to be(true)
      expect(outcome(-1.0, -limit + 0.001).beats_chance?).to be(false)
      expect(outcome(-1.0, limit + 0.001).beats_chance?).to be(false)
    end

    it "can't be beaten while a group has a single change" do
      since = era(-1.0).with(spreads: [nil, 1.0])

      expect(described_class.new(pattern: pattern, before: era(-1.0), since: since).beats_chance?).to be(false)
    end
  end
end
