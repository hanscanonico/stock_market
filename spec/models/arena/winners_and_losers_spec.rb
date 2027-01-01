# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::WinnersAndLosers do
  let(:day) { Date.new(2026, 11, 2) }
  let(:rules) { %w[bollinger_breakout dog_of_week] }

  let(:names) { (1..).each }

  def held(group, gain, sold: false, counted: true, on: day, after: nil, asset_id: names.next, by_close: gain)
    Arena::WinnersAndLosers::Case.new(group: group, asset_id: asset_id, day: on, gain: gain, by_close: by_close,
                                      sold: sold, counted: counted, after: after)
  end

  # +winners+ and +losers+: [sold, kept].
  def positions(group, winners:, losers:, on: day)
    [[5, winners], [-5, losers]].flat_map do |gain, (sold, kept)|
      Array.new(sold) { held(group, gain, sold: true, on: on) } + Array.new(kept) { held(group, gain, on: on) }
    end
  end

  def tally(cases) = described_class.from(cases, rules: rules)

  it "holds the figures of Odean's people, 1987 to 1993" do
    expect(described_class::PEOPLE).to have_attributes(winners: 93_541, winners_sold: 13_883, losers: 122_278,
                                                       losers_sold: 11_930)
  end

  it "counts each version's winning and losing positions, sold or kept, on the days with a sale", :aggregate_failures do
    cases = positions("claude-opus-5-5", winners: [5, 20], losers: [20, 5]) + [held("claude-opus-5-5", 5, counted: false)]
    row = tally(cases).versions.sole

    expect(row).to have_attributes(winners: 25, winners_sold: 5, losers: 25, losers_sold: 20)
    expect([row.winners_pct, row.losers_pct]).to eq([20.0, 80.0])
  end

  it "counts a version keeping or selling a name once that day, however many rounds held it" do
    cases = positions("claude-opus-5-5", winners: [5, 20], losers: [20, 5])

    expect(tally(cases + cases.first(3)).versions.sole).to have_attributes(winners: 25, losers: 25)
  end

  it "keeps versions apart in the registry's order, rules after them in the order given", :aggregate_failures do
    cases = positions("dog_of_week", winners: [1, 0], losers: [0, 1]) + positions("claude-opus-5-5", winners: [1, 0], losers: [0, 1]) +
            positions("bollinger_breakout", winners: [1, 0], losers: [0, 1]) + positions("claude-haiku-5-5", winners: [1, 0], losers: [0, 1])
    found = tally(cases)

    expect(found.versions.map(&:group)).to eq(%w[claude-haiku-5-5 claude-opus-5-5])
    expect(found.rules.map(&:group)).to eq(rules)
  end

  it "tells a version ready from its 50th position" do
    cases = positions("claude-opus-5-5", winners: [0, 25], losers: [0, 25]) +
            positions("claude-opus-5-6", winners: [0, 25], losers: [0, 24])

    expect(tally(cases).ready.map(&:group)).to eq(%w[claude-opus-5-5])
  end

  it "needs winning and losing positions both before a version is ready" do
    expect(tally(positions("claude-opus-5-5", winners: [0, 0], losers: [30, 30])).ready).to be_empty
  end

  it "adds up the ready versions together, and only them" do
    cases = positions("claude-opus-5-5", winners: [5, 20], losers: [20, 5]) +
            positions("claude-haiku-5-5", winners: [10, 15], losers: [15, 10]) +
            positions("claude-opus-5-6", winners: [1, 0], losers: [1, 0])

    expect(tally(cases).together).to have_attributes(winners: 50, winners_sold: 15, losers: 50, losers_sold: 35)
  end

  it "has nothing together with a single version ready", :aggregate_failures do
    found = tally(positions("claude-opus-5-5", winners: [5, 20], losers: [20, 5]))

    expect(found.together).to be_nil
    expect(found.headline).to eq(found.versions.sole)
  end

  it "puts each edge of the bands of gain or loss on the side of the smaller move" do
    ready = positions("claude-opus-5-5", winners: [0, 25], losers: [0, 25])
    edges = [-10, -5, -2, -0.1, 2, 5, 10].map { |gain| held("claude-opus-5-5", gain, counted: false) }
    bands = tally(ready + edges).bands.to_h { |band| [band.from, band.positions] }

    expect(bands).to eq(-Float::INFINITY => 1, -10 => 26, -5 => 1, -2 => 1, 2 => 1, 5 => 26, 10 => 1)
  end

  it "sorts the bands by the day's close, with the positions that count as neither on Odean's terms" do
    ready = positions("claude-opus-5-5", winners: [0, 25], losers: [0, 25])
    neither = held("claude-opus-5-5", nil, by_close: 3)
    found = tally(ready + [neither])

    expect([found.versions.sole.positions, found.bands.find { |band| band.from == 2 }&.positions]).to eq([50, 1])
  end

  it "names each band by its edges", :aggregate_failures do
    labels = described_class::BAND_STARTS.zip([*described_class::BAND_STARTS.drop(1), nil])
                                         .map { |from, to| described_class::Band.new(from:, to:, positions: 1, sold: 0).label }

    expect(labels).to eq([[:loss_from, 10], [:loss, 5, 10], [:loss, 2, 5], [:loss_up_to, 2], [:gain_up_to, 2],
                          [:gain, 2, 5], [:gain, 5, 10], [:gain_from, 10]])
  end

  describe "what the winners kept and the losers sold did next" do
    let(:ready) { positions("claude-opus-5-5", winners: [0, 25], losers: [0, 25], on: day - 1) }

    # +gaps+: on each day, a winner kept that did that many points better than a loser sold at zero.
    def measured(gaps, every: 7)
      gaps.each_with_index.flat_map do |gap, i|
        on = day + (every * i)
        [held("claude-opus-5-5", 5, on: on, after: gap), held("claude-opus-5-5", -5, sold: true, on: on, after: 0)]
      end
    end

    it "counts a name kept or sold on one day once, in however many rounds" do
      twice = measured([3]) * 2

      expect(tally(ready + twice).paid).to have_attributes(kept: 1, sold: 1, days: 1, mean: 3)
    end

    it "says it is too early while the days measured cover under six months, whatever the range" do
      expect(tally(ready + measured([3, 4, 5, 3, 4, 5], every: 30)).paid)
        .to have_attributes(kind: :early, low: be > 0)
    end

    it "takes the days in blocks of four weeks from the first" do
      expect(tally(ready + measured([3, 4, 5, 6, 3], every: 7)).paid).to have_attributes(days: 5, blocks: 2)
    end

    it "says it is too early with fewer than six blocks, however long they span" do
      spread = measured([3]) + measured([4]).map { |found| found.with(day: day >> 6) }

      expect(tally(ready + spread).paid).to have_attributes(blocks: 2, kind: :early)
    end

    it "can call it likely from six months to the day" do
      days = measured([3, 4, 5, 3, 4, 5], every: 31) + measured([4]).map { |found| found.with(day: day >> 6) }
      a_day_short = days.map { |found| found.day == day >> 6 ? found.with(day: (day >> 6) - 1) : found }

      expect([tally(ready + days).paid.kind, tally(ready + a_day_short).paid.kind]).to eq(%i[likely early])
    end

    it "calls it likely once they cover six months and every draw, with any day left out, agrees" do
      expect(tally(ready + measured([3, 4, 5, 3, 4, 5, 4], every: 31)).paid)
        .to have_attributes(kind: :likely, days: 7, blocks: 7)
    end

    it "finds the other way round too" do
      expect(tally(ready + measured([-3, -4, -5, -3, -4, -5, -4], every: 31)).paid.kind).to eq(:likely)
    end

    it "says it is too early while the range holds zero" do
      expect(tally(ready + measured([-3, 4, -5, 3, -4, 5, 1], every: 31)).paid.kind).to eq(:unclear)
    end

    it "has nothing to say without a winner kept and a loser sold" do
      expect(tally(ready + [held("claude-opus-5-5", 5, after: 3)]).paid).to be_nil
    end

    it "leaves out a version not ready" do
      expect(tally(ready + measured([3]).map { |found| found.with(group: "claude-opus-5-6") }).paid).to be_nil
    end
  end
end
