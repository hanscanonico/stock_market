# frozen_string_literal: true

require "rails_helper"

RSpec.describe FedRateCycles::TurnsService do
  let!(:dates) { seed_fed_market }

  def result = described_class.call
  def turn(date) = result.turns.find { it.decision.date == date }
  def row(kind, horizon) = result.rows.fetch(kind).find { it.horizon == horizon }

  it "starts each turn at the close of the day of the decision, or of the next session", :aggregate_failures do
    saturday = dates[200..].find(&:friday?) + 1

    expect(result.turns.map(&:kind)).to eq(%i[cut raised cut raised])
    expect(turn(dates[50]).date).to eq(dates[50])
    expect(turn(saturday).date).to eq(saturday + 2)
    expect(turn(dates[10])).to be_nil
    expect(result).to have_attributes(first_date: dates[50], as_of: dates.last)
  end

  it "measures what followed over each horizon, and the line up to two years", :aggregate_failures do
    latest = turn(dates[650])

    expect(result.horizons).to eq(month: 21, quarter: 63, half: 126, year: 252, two_years: 504)
    expect(turn(dates[50]).changes.map { it.round(2) }).to eq([3.82, 11.45, 22.91, 45.82, 91.64])
    expect(latest.changes).to eq([-1.826086957, nil, nil, nil, nil])
    expect(latest).to have_attributes(sessions: 49, since: -4.260869565)
    expect(latest.line.values_at(0, 21)).to eq([1, 0.9817])
    expect(turn(dates[50]).line.size).to eq(505)
  end

  it "sets the turns before the one under way beside any day since the first turn", :aggregate_failures do
    expect(row(:raised, :month).cases).to have_attributes(total: 1, rises: 1)
    expect(row(:cut, :month).cases).to have_attributes(total: 2, rises: 2)
    expect(row(:cut, :two_years).cases).to have_attributes(total: 1, rises: 1)
    expect(row(:raised, :month).any).to eq(row(:cut, :month).any)
    expect(row(:raised, :month).any.total).to eq(700 - 50 - 21)
  end

  it "tests no gap against chance under five turns" do
    expect(result.rows.values.flatten.map(&:rise_chance).uniq).to eq([nil])
  end

  it "tests the gaps against chance from five turns", :aggregate_failures do
    stub_const("#{described_class}::FEWEST_TURNS", 2)

    expect(row(:cut, :month).rise_chance.higher?).to be(true)
    expect(row(:raised, :month).rise_chance).to be_nil
  end

  it "tests a kind against chance with five earlier turns of it, and not the other with four", :aggregate_failures do
    stub_fed_decisions((0..10).map { |change| [dates[10 + (50 * change)], change.even? ? 1.5 : 1.25] })

    expect(row(:cut, :month).rise_chance).to be_present
    expect(row(:raised, :month).rise_chance).to be_nil
    expect(result.questions).to eq(3)
  end

  it "asks one question per kind and horizon with five earlier turns known, and says how often luck makes one rare",
     :aggregate_failures do
    stub_fed_decisions((0..11).map { |change| [dates[5 + (45 * change)], change.even? ? 1.5 : 1.25] })

    expect(result.questions).to eq(4 + 3)
    expect(result.luck).to be_between(0, 100)
  end

  it "says how often luck makes one of two questions rare" do
    sessions = [*(1..9).map { it * 10 }, 600, 660]
    stub_fed_decisions(sessions.each_with_index.map { |session, change| [dates[session], change.even? ? 1.5 : 1.25] })

    expect([result.questions, result.luck]).to match([2, be_between(0, 100)])
  end

  it "says nothing of luck with a single question" do
    sessions = [*(1..9).map { it * 10 }, 650, 660]
    stub_fed_decisions(sessions.each_with_index.map { |session, change| [dates[session], change.even? ? 1.5 : 1.25] })

    expect([result.questions, result.luck]).to eq([1, nil])
  end

  it "has nothing to show before the first turn has a close" do
    stub_fed_decisions([[dates.last + 1, 1.5], [dates.last + 2, 1.25]])

    expect(result).to be_nil
  end

  it "leaves a turn out until its day has a close" do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates.last + 1, 1.5]])

    expect(result.turns.map(&:kind)).to eq(%i[cut])
  end

  it "leaves out a turn from before the closes begin", :aggregate_failures do
    stub_fed_decisions([[dates.first - 30, 1.5], [dates.first - 11, 1.25], [dates.first - 10, 1.5], [dates[50], 1.25]])

    expect(result.turns.map(&:date)).to eq([dates.first, dates[50]])
    expect(result.turns.first.decision.date).to eq(dates.first - 10)
  end
end
