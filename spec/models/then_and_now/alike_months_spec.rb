# frozen_string_literal: true

require "rails_helper"

RSpec.describe ThenAndNow::AlikeMonths do
  let(:tent) { [100.0, 102, 104, 102, 100] }
  let(:dates) { (Date.new(1990, 1, 1)..).lazy.select(&:on_weekday?).first(400) }
  let(:month_ends) { dates.each_index.select { |i| i < dates.size - 1 && dates[i].month != dates[i + 1].month } }
  # A steady rise, with the shape of the tent in the last closes of the months given.
  let(:closes) do
    rising = dates.each_index.map { |i| 100 + (i * 0.1) }
    tents.each { |i| (0..4).each { |back| rising[i - 4 + back] = rising[i - 4] + ((tent[back] - 100) * 3) } }
    rising
  end
  let(:tents) { month_ends.values_at(2, 3, 8) }

  def result(bars = dates.zip(closes), target: tent, threshold: 0.9, year: 30, holes: [], excluded: nil)
    described_class.of(bars: bars, target: target, threshold: threshold, year: year, holes: holes, excluded: excluded)
  end

  it "counts the month-ends whose last closes are at least as alike, but for the month still under way", :aggregate_failures do
    found = result

    expect(found.alike).to eq(3)
    expect(found.months).to eq(month_ends.size)
    expect(found.first_date).to eq(dates[month_ends.first])
  end

  it "groups alike months into spells, a spell ending after a year without one", :aggregate_failures do
    spells = result.spells

    expect(spells.map(&:months)).to eq([2, 1])
    expect(spells.map(&:first_date)).to eq(dates.values_at(tents[0], tents[2]))
    expect(spells.first.last_date).to eq(dates[tents[1]])
  end

  it "keeps the spells together while less than a year passes between alike months" do
    expect(result(year: month_ends[8] - month_ends[3]).spells.map(&:months)).to eq([3])
  end

  it "sets what followed the alike months a year later beside what followed any month", :aggregate_failures do
    found = result

    expect(found.after_alike.total).to eq(3)
    expect(found.after_alike.change).to be_within(1e-9).of(((closes[tents[1] + 30] / closes[tents[1]]) - 1) * 100)
    expect(found.after_any.total).to eq(month_ends.count { |i| i + 30 < closes.size })
  end

  it "leaves out the month-ends whose closes share sessions with the target", :aggregate_failures do
    first = tents[2] - 4

    expect(result(excluded: (first + 4)..(first + 6)).alike).to eq(2)
    expect(result(excluded: (first - 3)..(first - 1)).alike).to eq(3)
  end

  it "counts how many alike months look as much like a straight line going up", :aggregate_failures do
    expect(result.straight).to eq(0)
    expect(result(target: [1.0, 2, 3, 4, 5]).straight_share).to eq(100)
  end

  it "compares no month whose closes start before New York stopped trading on Saturdays" do
    old_dates = (Date.new(1952, 4, 1)..).lazy.select(&:on_weekday?).first(400)

    expect(result(old_dates.zip(closes)).first_date).to eq(Date.new(1952, 6, 30))
  end

  it "compares no month whose closes cross a hole in the history" do
    before = dates.take_while { |date| date <= Date.new(1990, 6, 15) }
    holed = before + (Date.new(1990, 7, 27)..).lazy.select(&:on_weekday?).first(dates.size - before.size)
    ends = holed.each_index.select { |i| i >= 4 && i < holed.size - 1 && holed[i].month != holed[i + 1].month }

    expect(ends.map { holed[it] }).to include(Date.new(1990, 7, 31))
    expect(result(holed.zip(closes), holes: [before.size]).months).to eq(ends.size - 1)
  end

  it "compares a month whose closes start on the session after a hole, but not one whose last close is" do
    expect([result(holes: [tents[2] - 4]).alike, result(holes: [tents[2]]).alike]).to eq([3, 2])
  end

  it "counts from the first month whose closes start on the first five-day week" do
    june = (Date.new(1952, 6, 2)..).lazy.select(&:on_weekday?).first(60)

    expect(result(june.zip(closes), target: closes.first(21)).first_date).to eq(Date.new(1952, 6, 30))
  end

  it "leaves out a month-end whose last close is the first of the target" do
    first = tents[2] - 4

    expect(result(excluded: (first - 3)..first).alike).to eq(2)
  end

  it "has no year-later change for a month-end a year before the last close, which may not be over" do
    expect(result(year: dates.size - month_ends.last).after_any.total).to eq(month_ends.size - 1)
  end

  context "with wandering closes and a hole" do
    let(:walk) do
      random = Random.new(7)
      steps = (Date.new(1990, 1, 1)..).lazy.select(&:on_weekday?).first(700)
      days = steps.first(300) + steps.drop(300).map { it + 40 }
      days.each_with_object([]) { |day, bars| bars << [day, (bars.last&.last || 100.0) * (1 + ((random.rand - 0.48) * 0.04))] }
    end
    let(:target) { walk[100..140].map { |_, close| close * (1 + (Math.sin(close) * 0.01)) } }

    def pearson(lefts, rights)
      left_mean = lefts.sum / lefts.size
      right_mean = rights.sum / rights.size
      products = lefts.zip(rights).sum { |left, right| (left - left_mean) * (right - right_mean) }
      products / Math.sqrt(lefts.sum { (it - left_mean)**2 } * rights.sum { (it - right_mean)**2 })
    end

    def ends
      found = (40...(walk.size - 1)).reject { |i| walk[i].first.month == walk[i + 1].first.month }
      found.reject { |i| ((i - 40)...i).any? { |j| walk[j + 1].first - walk[j].first > 31 } }
    end

    def likeness(session, line = target) = pearson(walk[(session - 40)..session].map(&:last), line).round(2)

    def counted(threshold)
      alike = ends.select { |i| likeness(i) >= threshold.round(2) }
      [ends.size, alike.size, alike.count { |i| likeness(i, (0..40).map(&:to_f)) >= threshold.round(2) }]
    end

    it "counts the same months as a plain correlation, at the edge of the threshold too", :aggregate_failures do
      edges = ends.map { likeness(it) }.sort.values_at(-3, -10)

      [0.2, *edges, edges.first + 0.004].each do |threshold|
        found = described_class.of(bars: walk, target: target, threshold: threshold, year: 30, holes: [300])

        expect([found.months, found.alike, found.straight]).to eq(counted(threshold))
      end
    end
  end

  it "has no answer without a month-end that has closes enough before it" do
    expect(result(dates.first(15).zip(closes))).to be_nil
  end
end
