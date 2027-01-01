# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::TradingHelped do
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:haiku) { create(:arena_agent, strategy_key: "claude_haiku") }

  # A nil gap is a round that traded on its first day only.
  def play(agent, gaps, model: "claude-opus-5-5", from: 0)
    play_rounds(agent, gaps.map { |gap| [gap || 0, 0] }, model: model, from: from)
  end

  def helped(rounds) = described_class.build(rounds: rounds)

  it "sets each version's rounds that traded later against their first purchases", :aggregate_failures do
    rounds = play(opus, [-2, 1, nil, -3, -1, -4])
    row = helped(rounds).rows.sole

    expect(row).to have_attributes(model: "claude-opus-5-5", traded_later: 5, helped: 1)
    expect(row.rounds.size).to eq(6)
    expect(row.traded_pct).to eq(-1.8)
    expect(row.kept_pct).to eq(0)
  end

  it "keeps model versions apart, in the registry's order, and leaves out of the whole a version too new to tell",
     :aggregate_failures do
    rounds = play(opus, [-1] * 6) + play(opus, [2], model: "claude-opus-5-6", from: 6) +
             play(haiku, [-2] * 6, model: "claude-haiku-5-5")
    helped = helped(rounds)

    expect(helped.rows.map(&:model)).to eq(%w[claude-haiku-5-5 claude-opus-5-5 claude-opus-5-6])
    expect(helped.too_new.map(&:model)).to eq(%w[claude-opus-5-6])
    expect(helped.total).to have_attributes(traded_later: 12, traded_pct: -1.5)
    expect(helped.verdict).to have_attributes(kind: :cost, rounds: 12, days: 6, low: -1.5, high: -1.5)
  end

  it "has no whole with a single version ready" do
    expect(helped(play(opus, [-1] * 5)).total).to be_nil
  end

  it "says it is too early to tell under the Arena's minimum of rounds that traded later" do
    expect(helped(play(opus, [-1, -2, -3, -4, nil])).verdict).to have_attributes(kind: :too_early, rounds: 4)
  end

  context "with the minimum of rounds, on fewer starting days than it takes to call it likely" do
    it "tells, but calls it unclear" do
      expect(helped(play(opus, [-1, -2, -3, -4, -5])).verdict).to have_attributes(kind: :unclear, days: 5)
    end
  end

  it "calls it likely from that number of starting days" do
    expect(helped(play(opus, [-1, -2, -3, -4, -5, -6])).verdict).to have_attributes(kind: :cost, days: 6)
  end

  context "when every redrawing of the starting days says so" do
    it "finds that trading helped" do
      expect(helped(play(opus, [1, 2, 0.5, 3, 1, 1.5])).verdict).to have_attributes(kind: :helped, mean: 1.5)
    end
  end

  context "when the redrawn days fall on both sides of zero" do
    it "calls it unclear", :aggregate_failures do
      verdict = helped(play(opus, [-3, 2, -1, 3, -2, 1])).verdict

      expect(verdict.kind).to eq(:unclear)
      expect(verdict.low).to be < 0
      expect(verdict.high).to be > 0
    end
  end

  it "draws the same range whatever order the rounds come in" do
    rounds = play(opus, [-3, 2, -1, 3, -2, 0.5])

    expect(helped(rounds.reverse).verdict).to eq(helped(rounds).verdict)
  end

  it "holds 9 draws in 10 of the average gap, from a fixed seed", :aggregate_failures do
    verdict = helped(play(opus, [-3.1, 2.3, -1.7, 3.9, -2.2, 0.6])).verdict

    expect(verdict.low).to be_within(1e-9).of(-5 / 3.0)
    expect(verdict.high).to be_within(1e-9).of(1.6166666666666665)
  end

  context "with a range that rounds to zero" do
    it "calls it unclear rather than a cost" do
      expect(helped(play(opus, [-0.04] * 5)).verdict.kind).to eq(:unclear)
    end
  end

  context "with a gain that rounds to zero" do
    it "calls it unclear rather than help" do
      expect(helped(play(opus, [0.04] * 5)).verdict.kind).to eq(:unclear)
    end
  end

  context "with a cost that turns on a single starting day" do
    it "calls it unclear, with the average gap", :aggregate_failures do
      verdict = helped(play(opus, [-1, -1, -1, -1, -6, 1])).verdict

      expect(verdict).to have_attributes(kind: :unclear, mean: -1.5)
      expect(verdict.high).to be < 0
    end
  end

  context "with a cost that holds with any starting day left out, though one day helped" do
    it "finds it likely" do
      expect(helped(play(opus, ([-1] * 6) + [-6, 1])).verdict.kind).to eq(:cost)
    end
  end

  context "with every round begun on the same day" do
    it "calls it unclear, as no day can be left out" do
      rounds = Array.new(5) do
        round_with_first_purchases(create(:arena_agent, strategy_key: "claude_opus"), Date.new(2026, 11, 2), real: -1,
                                                                                                             kept: 0)
      end

      expect(helped(rounds).verdict).to have_attributes(kind: :unclear, days: 1, rounds: 5)
    end
  end

  it "leaves out a round without a kept value" do
    rounds = play(opus, [-1] * 5)
    rounds.first.update!(kept_value: nil)

    expect(helped(rounds).rows.sole.rounds.size).to eq(4)
  end
end
