# frozen_string_literal: true

require "rails_helper"

RSpec.describe WarsAndAttacks::CasesService do
  let(:dates) { seed_war_market }
  let(:saturday) { dates[490..].find(&:friday?) + 1 }

  def result = described_class.call
  def found(key) = result.cases.find { it.event.key == key }
  def row(horizon) = result.rows.find { it.horizon == horizon }
  def figure(name) = result.figures.find { it.name == name }

  before do
    stub_war_list(during: { news: dates[101] }, after_close: { news: dates[300], after_close: true },
                  weekend: { news: saturday }, before_the_closes: { news: dates.first })
  end

  it "starts each clock at the last close before the news, that day's after the close", :aggregate_failures do
    expect(found("during")).to have_attributes(date: dates[100], next_date: dates[101])
    expect(found("after_close").date).to eq(dates[300])
    expect(found("weekend").date).to eq(saturday - 1)
    expect(found("before_the_closes")).to be_nil
    expect(result).to have_attributes(first_date: dates[100], as_of: dates.last)
  end

  it "measures what followed over each horizon, from that close", :aggregate_failures do
    expect(result.rows.map(&:sessions)).to eq([1, 21, 63, 126, 252])
    expect(found("during").changes.map { it.round(2) }).to eq([-0.5, -9.5, 11.5, 43.0, 106.0])
    expect(found("during")).to have_attributes(low: -10.0, back: 40)
    expect(found("during").line.values_at(0, 20, 252)).to eq([1, 0.9, 2.06])
    expect(found("during").line.size).to eq(253)
  end

  it "dates the end of each line: a year of sessions later, or the last close before that", :aggregate_failures do
    expect(found("during").line_end).to eq(dates[352])
    expect(found("weekend").line_end).to eq(dates.last)
  end

  it "counts 0 sessions to come back for a case that never closed lower within a year" do
    expect(found("after_close")).to have_attributes(low: 0.0, back: 0)
  end

  it "leaves out what a year not over yet can't tell", :aggregate_failures do
    weekend = found("weekend")

    expect(weekend.changes.last(2)).to eq([nil, nil])
    expect(weekend).to have_attributes(low: nil, back: nil)
    expect(row(:year).cases.total).to eq(2)
    expect(figure(:back)).to have_attributes(cases: 20, count: 2)
  end

  it "sets any day since the first case beside the cases", :aggregate_failures do
    expect(row(:session).any).to have_attributes(total: 499, rises: 479)
    expect(row(:session).cases).to have_attributes(total: 3, rises: 2)
    expect(figure(:deep)).to have_attributes(cases: 50.0, count: 2)
    expect(figure(:deep).any).to eq(100.0 / 248)
    expect(figure(:low).cases).to eq(-5.0)
  end

  it "tests no gap against chance under 20 cases", :aggregate_failures do
    expect(result.rows.map(&:chance).uniq).to eq([nil])
    expect(result.figures.map(&:chance).uniq).to eq([nil])
  end

  context "with enough cases to test" do
    before { stub_const("#{described_class}::FEWEST_CASES", 2) }

    it "tests the middle change and the share higher against random groups of ordinary days", :aggregate_failures do
      expect(row(:session).chance).to be_a(MarketEvents::Chance)
      expect(row(:session).rise_chance.higher?).to be(false)
      expect(figure(:deep).chance.higher?).to be(true)
    end
  end

  context "with a low met twice in the year" do
    let(:dates) { seed_sp500(Date.new(2020, 1, 6), 120, 100, 90, 80, 95, 100, 90, 80, 95, 100, *(101..700)) }

    before { stub_war_list(during: { news: dates[2] }) }

    it "counts the sessions back from the first of the lows" do
      expect(found("during")).to have_attributes(low: -20.0, back: 4)
    end
  end

  context "with a close exactly back at the level" do
    let(:dates) { seed_sp500(Date.new(2020, 1, 6), 100, 90, 100, 95, *(101..700)) }

    before { stub_war_list(during: { news: dates[1] }, left_out: { news: dates[2], lists: %w[lpl carson] }) }

    it "counts the sessions to that close, and leaves out an event one set of data names", :aggregate_failures do
      expect(found("during")).to have_attributes(low: -10.0, back: 2)
      expect(result.cases.size).to eq(1)
    end
  end

  it "answers nothing with no event within the closes" do
    stub_war_list(before_the_closes: { news: dates.first })
    expect(result).to be_nil
  end

  it "answers nothing without the index" do
    Asset.find_by(symbol: "^GSPC").destroy
    expect(result).to be_nil
  end
end
