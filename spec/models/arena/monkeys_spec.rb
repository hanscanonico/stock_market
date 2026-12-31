# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Monkeys do
  def pool(count, category: :stock) = build_stubbed_list(category, count).index_with(100.0)
  def prices(opening, change: 1.0) = opening.to_h { |asset, price| [asset.id, price * change] }

  it "pays an agent's cost to buy, and nothing more", :aggregate_failures do
    shares = pool(8)
    coins = pool(8, category: :crypto)

    expect(described_class.new(shares, seed: 1).returns(prices(shares)).uniq.map { |pct| pct.round(6) })
      .to eq([((1 / 1.0005) - 1) * 100].map { |pct| pct.round(6) })
    expect(described_class.new(coins, seed: 1).returns(prices(coins)).first)
      .to be_within(1e-9).of(((1 / (1.002 * 1.0025)) - 1) * 100)
  end

  it "holds five different assets in equal parts" do
    opening = pool(5)
    moved = prices(opening).merge(opening.keys.first.id => 150.0)

    expect(described_class.new(opening, seed: 1).returns(moved).uniq.map { |pct| pct.round(4) })
      .to eq([((1.1 / 1.0005) - 1) * 100].map { |pct| pct.round(4) })
  end

  it "draws the same books from the same seed, whatever the order of the assets", :aggregate_failures do
    opening = pool(30)
    moved = opening.keys.each_with_index.to_h { |asset, i| [asset.id, 100.0 + i] }
    returns = described_class.new(opening, seed: 7).returns(moved)

    expect(described_class.new(opening.to_a.reverse.to_h, seed: 7).returns(moved)).to eq(returns)
    expect(described_class.new(opening, seed: 8).returns(moved)).not_to eq(returns)
    expect(returns).to eq(returns.sort)
  end

  it "keeps the 5%, 50% and 95% lines" do
    expect(described_class.line((0...1000).map { |n| n + 0.123456 })).to eq([50.1235, 500.1235, 950.1235])
  end

  it "counts the monkeys that did worse, and not those level with it", :aggregate_failures do
    returns = [-1.0, 0.0, 0.0, 2.5]

    expect(described_class.place(returns, 0.0).beaten).to eq(1)
    expect(described_class.place(returns, 0.00005).beaten).to eq(1)
    expect(described_class.place(returns, 0.0002).beaten).to eq(3)
    expect(described_class.place(returns, 3).beaten).to eq(4)
    expect(described_class.place(returns, -2).beaten).to eq(0)
    expect(described_class.place([1 - Arena::Monkeys::TIE], 1).beaten).to eq(0)
  end

  it "calls a place above or below only beyond the line drawn there" do
    returns = (0...1000).map(&:to_f)
    low, _, high = described_class.line(returns)

    expect([high + 0.5, high, low + 0.5, low - 0.5].map { |pct| described_class.place(returns, pct).verdict })
      .to eq(%i[above within within below])
  end

  it "says how often luck puts one of several agents ahead of 95% of their monkeys", :aggregate_failures do
    expect(described_class.one_above_by_luck(1)).to be_within(1e-9).of(0.05)
    expect(described_class.one_above_by_luck(12)).to be_within(1e-4).of(0.4596)
  end
end
