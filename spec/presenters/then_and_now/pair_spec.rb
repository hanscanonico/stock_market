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

  def legs(older) = pair([100.0, 101, 102], older).legs.map { [it.session, it.kind, it.drop&.round(6)] }

  it "tells how the older line went on, in order: its rise to a new high, then the low of a deep fall", :aggregate_failures do
    shown = pair([100.0, 101, 102], [100.0, 110, 120, 150, 130, 90, 95])

    expect(shown.legs.map { [it.session, it.kind, it.newer] }).to eq([[3, :peak, nil], [5, :low, nil]])
    expect(shown.legs.first.older).to be_within(1e-9).of(50)
    expect(shown.legs.last.drop).to be_within(1e-9).of(40)
    expect(shown.rows.last(3)).to eq([*shown.legs, shown.end_row])
    expect(shown.end_row).to have_attributes(session: 6, kind: :end)
  end

  it "keeps only the deepest fall and the last one not made up, past three legs, and still ends where the line stops",
     :aggregate_failures do
    shown = pair([100.0, 101, 102], [100.0, 101, 102, 70, 110, 80, 120, 90, 130, 95, 100])

    expect(shown).to be_shortened
    expect(shown.legs.map { [it.session, it.kind, it.made_up] }).to eq([[3, :low, true], [9, :low, false]])
    expect(shown.rows.filter_map(&:kind)).to eq(%i[low low end])
  end

  it "tells all the legs up to three" do
    expect(pair([100.0, 101, 102], [100.0, 101, 102, 70, 110, 80, 100]).legs.map(&:kind)).to eq(%i[low peak low])
  end

  context "when the line was below an earlier, higher close where a leg starts" do
    it "says", :aggregate_failures do
      below = pair([100.0, 101, 102], [100.0, 150, 120, 140, 100, 110])
      above = pair([100.0, 101, 102], [100.0, 110, 120, 140, 100, 110])

      expect(below.legs.map { [it.kind, it.below_top] }).to eq([[:peak, true], [:low, true]])
      expect(above.legs.map { [it.kind, it.below_top] }).to eq([[:peak, false], [:low, false]])
    end
  end

  it "tells no rise that would read as 0%" do
    expect(legs([100.0, 101, 102, 102.4, 101])).to eq([])
  end

  it "tells a deep fall before a higher peak first, then the higher peak" do
    expect(legs([100.0, 110, 120, 90, 80, 100, 121, 130, 125])).to eq([[4, :low, 33.333333], [7, :peak, nil]])
  end

  it "counts a fall as deep from 20% below the highest close so far", :aggregate_failures do
    expect(legs([100.0, 110, 120, 96, 130])).to eq([[3, :low, 20.0], [4, :peak, nil]])
    expect(legs([100.0, 110, 120, 96.1, 130])).to eq([[4, :peak, nil]])
  end

  it "takes the low of each deep fall up to the session that makes up the loss" do
    expect(legs([100.0, 110, 120, 90, 95, 85, 120, 88, 140])).to eq([[5, :low, 29.166667], [7, :low, 26.666667], [8, :peak, nil]])
  end

  it "keeps the deep fall that never made up its loss, and says so", :aggregate_failures do
    shown = pair([100.0, 101, 102], [100.0, 110, 120, 70, 90, 60, 80])

    expect(shown.legs.map { [it.session, it.kind, it.drop.round(6), it.made_up] }).to eq([[5, :low, 50.0, false]])
    expect(pair([100.0, 101, 102], [100.0, 110, 120, 90, 125]).legs.first.made_up).to be(true)
  end

  it "counts the highs from the session reached, not from before it" do
    expect(legs([200.0, 100, 50, 48, 70, 52])).to eq([[4, :peak, nil], [5, :low, 25.714286]])
  end

  it "tells nothing where the older line neither rose higher nor fell deeply, or stops with the newer one", :aggregate_failures do
    expect(legs([100.0, 110, 120, 115, 100, 118])).to eq([])
    expect(legs([100.0, 110, 120])).to eq([])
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
