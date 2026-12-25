# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::DailyMoves do
  days = (Date.new(2026, 1, 1)..Date.new(2026, 6, 29)).to_a

  # The same rises and falls on every run, unlike any other seed's.
  def closes(days, seed:)
    random = Random.new(seed)
    price = 100.0
    days.index_with { price *= 1 + random.rand(-0.03..0.03) }
  end

  def moves(closes, days) = described_class.new(1, closes, days)

  let(:market) { closes(days, seed: 1) }

  it "is 1 for an asset that makes the same moves at another price, and -1 for one that makes the opposite ones", :aggregate_failures do
    twice = market.transform_values { |close| close * 2 }
    opposite = market.transform_values { |close| 1 / close }

    expect(moves(market, days).correlation_with(moves(twice, days))).to be_within(1e-9).of(1)
    expect(moves(market, days).correlation_with(moves(opposite, days))).to be_within(1e-9).of(-1)
  end

  it "agrees with the usual formula, whichever of the two comes first", :aggregate_failures do
    other = market.merge(closes(days, seed: 2)) { |_, one, two| one + two }
    changes = [market, other].map { |series| series.values.each_cons(2).map { |before, after| Math.log(after / before) } }
    means = changes.map { |list| list.sum / list.size }
    from_means = changes.zip(means).map { |list, mean| list.map { |change| change - mean } }
    expected = from_means[0].zip(from_means[1]).sum { |one, two| one * two } /
               Math.sqrt(from_means.map { |list| list.sum { |change| change**2 } }.reduce(:*))

    expect(expected).to be_between(0.3, 0.95)
    expect(moves(market, days).correlation_with(moves(other, days))).to be_within(1e-9).of(expected)
    expect(moves(other, days).correlation_with(moves(market, days))).to be_within(1e-9).of(expected)
  end

  it "covers the days since the later of the two was listed" do
    late = market.transform_values { |close| close * 3 }.slice(*days.last(130))
    unlike_before = market.merge(closes(days.first(50), seed: 3))

    expect(moves(unlike_before, days).correlation_with(moves(late, days))).to be_within(1e-9).of(1)
  end

  it "is unknown for an asset listed too recently or that never moved", :aggregate_failures do
    recent = market.slice(*days.last(120))
    still = market.transform_values { 50.0 }

    expect(moves(market, days).correlation_with(moves(recent, days))).to be_nil
    expect(moves(market, days).correlation_with(moves(market.slice(*days.last(121)), days))).to be_within(1e-9).of(1)
    expect(moves(market, days).correlation_with(moves(still, days))).to be_nil
  end

  it "takes a day without a price for one without a move" do
    closed = moves(market.except(days[80]), days).moves

    expect(closed[80]).to eq(0.0)
    expect(closed[81]).to be_within(1e-12).of(Math.log(market[days[81]] / market[days[79]]))
  end
end
