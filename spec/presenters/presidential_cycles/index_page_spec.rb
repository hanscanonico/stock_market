# frozen_string_literal: true

require "rails_helper"

RSpec.describe PresidentialCycles::IndexPage do
  subject(:page) { described_class.build(today: Date.new(2026, 12, 22)) }

  # Third years gain 10% up to 1984 and 2% after; first years do the reverse; the other years lose 1%.
  def change(year)
    early = year < 1985
    { 1 => early ? 2.0 : 10.0, 3 => early ? 10.0 : 2.0 }.fetch(((year - 1929) % 4) + 1, -1.0)
  end

  def stub_returns(years, running: nil)
    rows = years.map { |year| Articles::CalendarReturnsService::Row.new(year: year, change: change(year), ytd: year == running, close: nil) }
    result = Articles::CalendarReturnsService::Result.new(as_of: Date.new(years.last, 12, 21), series: nil, rows: rows)
    allow(Articles::CalendarReturnsService).to receive(:call).with(symbol: "^GSPC", from_year: 1929).and_return(result)
  end

  it "numbers the years of a term from the one after the election", :aggregate_failures do
    expect([1929, 2025, 2026, 2027, 2028, 2029].map { |year| page.position_of(year) }).to eq([1, 1, 2, 3, 4, 1])
    expect(page.first_year_of(2028)).to eq(2025)
  end

  it "sums up finished years only, over all terms and over the last ten full ones", :aggregate_failures do
    stub_returns((1929..2026).to_a, running: 2026)

    expect(page.lines.map { |line| line.all_terms.total }).to eq([25, 24, 24, 24])
    expect(page.lines.map { |line| line.recent_terms.total }).to eq([10, 10, 10, 10])
    expect(page.any_year.all_terms.total).to eq(97)
    expect(page.any_year.recent_terms).to have_attributes(total: 40, rise_share: 50.0, average: 2.5)
    expect(page.indexes.sole.change).to eq(-1.0)
  end

  it "names the year of the term with the highest average of each period", :aggregate_failures do
    stub_returns((1929..2026).to_a, running: 2026)

    expect(page.best(:all_terms)).to have_attributes(position: 3)
    expect(page.best(:recent_terms)).to have_attributes(position: 1)
  end

  it "takes in a term as soon as its fourth year is over" do
    stub_returns((1989..2028).to_a)

    expect(page.lines.map { |line| line.recent_terms.total }).to eq([10, 10, 10, 10])
  end

  it "lists the terms from the newest, with a blank for a year that is missing or not over", :aggregate_failures do
    stub_returns([2021, 2022, 2024, 2025, 2026], running: 2026)

    expect(page.terms.map { |term| [term.first_year, term.last_year] }).to eq([[2025, 2028], [2021, 2024]])
    expect(page.terms.map(&:changes)).to eq([{ 1 => 10.0 }, { 1 => 10.0, 2 => -1.0, 4 => -1.0 }])
  end
end
