# frozen_string_literal: true

require "rails_helper"

RSpec.describe HalfYears::Index do
  # From the summer of 2001 on; the last half is under way.
  def index(*changes)
    halves = changes.map(&:to_f).each_with_index.map do |change, i|
      Assets::HalfYearsService::Half.new(last_month: Date.new(2001, 10) >> (6 * i), before: 100.0, close: 100.0 + change,
                                         change: change, complete: i < changes.size - 1)
    end
    result = Assets::HalfYearsService::Result.new(last_date: Date.new(2002, 12, 20), halves: halves)
    described_class.new(key: :sp500, name: "S&P 500", symbol: "^GSPC", currency: "USD", result: result)
  end

  it "counts a flat half as neither a rise nor a fall, and leaves out the half under way", :aggregate_failures do
    summers = index(10, 1, 0, 1, -5, 1, 20).summers

    expect([summers.total, summers.rises, summers.falls]).to eq([3, 1, 1])
    expect(summers.average).to be_within(0.001).of(5 / 3.0)
    expect(summers.grown(100)).to be_within(0.001).of(104.5)
  end

  it "follows a sum kept in the winters, in the summers and all year, up to the last complete half", :aggregate_failures do
    chart = index(10, -50, 20, 4).chart(1_000)

    expect(chart.readings.map(&:date)).to eq(%w[2001-04-30 2001-10-31 2002-04-30 2002-10-31].map { Date.iso8601(it) })
    expect(chart.readings.map { |reading| reading.amounts.map(&:round) })
      .to eq([[1_000, 1_000, 1_000], [1_000, 1_100, 1_100], [500, 1_100, 550], [500, 1_320, 660]])
  end

  it "pairs each summer with the winter after it, newest first" do
    changes = index(10, 1, 20, 2, 30).years.map { |year, *halves| [year, *halves.map { |half| half&.change }] }

    expect(changes).to eq([[2003, 30, nil], [2002, 20, 2], [2001, 10, 1]])
  end

  it "keeps the newest halves of each side" do
    expect(index(10, 1, 20, 2, 30, 3, 40).winters.last(2).changes).to eq([2, 3])
  end
end
