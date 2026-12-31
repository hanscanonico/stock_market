# frozen_string_literal: true

require "rails_helper"

RSpec.describe ThenAndNow::Pair do
  let(:service) { ThenAndNow::LineupService }

  def line(closes) = service::Line.new(symbol: "^IXIC", dates: closes.each_index.map { Date.new(2000, 1, 1) + it }, closes: closes)

  def pair(newer, older, months: nil)
    lineup = service::Lineup.new(newer: line(newer), older: line(older), compared: [newer.size, older.size].min - 1,
                                 likeness: 0.9, without_likeness: nil, months: months)
    described_class.new(lineup: lineup, newer_asset: nil, older_asset: nil)
  end

  def months(spells, straight: 1, alike: 2)
    outcome = ->(total) { EventOutcome.of(Array.new(total, 1.0)) }
    ThenAndNow::AlikeMonths::Result.new(
      first_date: Date.new(1990, 1, 31), months: 100, alike: alike, after_alike: outcome[2], after_any: outcome[90], straight: straight,
      spells: spells.map { ThenAndNow::AlikeMonths::Spell.new(first_date: nil, last_date: nil, months: 1, after: outcome[it]) }
    )
  end

  it "gives both changes at round numbers of sessions and at the last one they share", :aggregate_failures do
    shown = pair(Array.new(1_024) { 100.0 + it }, Array.new(1_024) { 100.0 + (2 * it) })

    expect(shown.rows.map(&:session)).to eq([250, 500, 750, 1_000, 1_023])
    expect(shown.rows.last).to have_attributes(newer: be_within(1e-9).of(1_023), older: be_within(1e-9).of(2_046), kind: nil)
    expect([shown.newer_change, shown.older_change]).to match([be_within(1e-9).of(1_023), be_within(1e-9).of(2_046)])
  end

  it "adds the peak of the older line after the newer one stops, and its low after the peak", :aggregate_failures do
    older = [100.0, 110, 120, 150, 130, 90, 95]
    shown = pair([100.0, 101, 102], older)

    expect(shown.rows.last(2).map { [it.session, it.kind, it.newer] }).to eq([[3, :peak, nil], [5, :low, nil]])
    expect(shown.peak.older).to be_within(1e-9).of(50)
  end

  it "has no peak where the older line never went higher, only its low", :aggregate_failures do
    shown = pair([100.0, 101, 102], [100.0, 110, 120, 115, 80, 85])

    expect(shown.peak).to be_nil
    expect(shown.low).to have_attributes(session: 4, kind: :low)
  end

  it "has neither once the older line stops with the newer one" do
    expect(pair([100.0, 101, 102], [100.0, 110, 120]).rows.map(&:kind)).to eq([nil])
  end

  it "says whether enough spells have a year after them for a share", :aggregate_failures do
    expect(pair([100.0, 101], [100.0, 99], months: months([3] * 10)).enough_spells?).to be(true)
    expect(pair([100.0, 101], [100.0, 99], months: months(([3] * 9) + [0])).enough_spells?).to be(false)
  end

  it "says whether most alike months looked as much like a plain rise", :aggregate_failures do
    expect(pair([100.0, 101], [100.0, 99], months: months([1], straight: 1, alike: 2))).to be_mostly_straight
    expect(pair([100.0, 101], [100.0, 99], months: months([1], straight: 0, alike: 2))).not_to be_mostly_straight
  end
end
