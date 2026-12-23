# frozen_string_literal: true

require "rails_helper"

RSpec.describe AverageCrosses::IndexPage do
  def cross(year, close, golden:)
    Articles::AverageCrossesService::Cross.new(date: Date.new(year, 1, 2), golden: golden, close: close, changes: [nil, nil, nil])
  end

  def index(*crosses)
    result = instance_double(Articles::AverageCrossesService::Result, crosses: crosses)
    described_class::Index.new(name: "S&P 500", symbol: "^GSPC", result: result)
  end

  it "pairs each death cross with the golden cross that followed, newest first", :aggregate_failures do
    found = index(cross(2001, 100.0, golden: false), cross(2002, 80.0, golden: true), cross(2003, 90.0, golden: false), cross(2004, 99.0, golden: true))

    expect(found.spells.map { |spell| [spell.death.date.year, spell.golden.date.year, spell.change.round(1)] })
      .to eq([[2003, 2004, 10.0], [2001, 2002, -20.0]])
    expect(found.deepest.death.date.year).to eq(2001)
  end

  it "keeps a golden cross without a death cross before it, and a death cross still waiting", :aggregate_failures do
    found = index(cross(2001, 80.0, golden: true), cross(2003, 90.0, golden: false))

    expect(found.spells.map { |spell| [spell.death&.close, spell.golden&.close, spell.change] }).to eq([[90, nil, nil], [nil, 80, nil]])
    expect(found.finished).to be_empty
  end
end
