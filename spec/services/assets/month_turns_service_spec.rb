# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::MonthTurnsService do
  let(:index) { create(:index, symbol: "^GSPC") }

  # Closes that move by +turn+ on the last session and the first three of each month, and by +other+ on the rest.
  def seed(from, to, turn:, other:, except: [])
    sessions = (from..to).select(&:on_weekday?) - except
    turns = sessions.group_by(&:beginning_of_month).values.flat_map { |month| [*month.first(3), month.last] }
    close = 10_000.0
    seed_asset_values(index, sessions) { |date, _i| { close: close *= turns.include?(date) ? turn : other } }
  end

  def call(**) = described_class.call(symbol: "^GSPC", **)

  it "sets the last session of each month and the first three of the next against the others", :aggregate_failures do
    seed(Date.new(2019, 11, 29), Date.new(2020, 3, 4), turn: 1.01, other: 0.999)
    overall = call.overall
    year = call.years.last

    expect(call.last_date).to eq(Date.new(2020, 2, 28))
    expect(overall.turns).to have_attributes(count: 12, rise_share: 100.0, average: be_within(0.001).of(1), total: be_within(0.001).of(((1.01**12) - 1) * 100))
    expect(overall.others).to have_attributes(count: 53, rise_share: 0.0, average: be_within(0.001).of(-0.1))
    expect([year.label, year.turns.count, year.others.count]).to eq([2020, 8, 35])
    expect(call.decades.map { |decade| [decade.label, decade.turns.count] }).to eq([[2010, 4], [2020, 8]])
  end

  it "counts sessions, not days: a holiday moves the turn", :aggregate_failures do
    holidays = [Date.new(2020, 1, 1), Date.new(2020, 1, 31)]
    seed(Date.new(2019, 12, 2), Date.new(2020, 2, 3), turn: 1.01, other: 1.0, except: holidays)

    expect(call.years.last.turns.count).to eq(4)
    expect(call.years.last.turns.total).to be_within(0.001).of(((1.01**4) - 1) * 100)
  end

  it "starts from the date asked for, measured from the close before", :aggregate_failures do
    seed(Date.new(2019, 11, 1), Date.new(2020, 2, 3), turn: 1.01, other: 1.0)

    expect(call(from: Date.new(2020, 1, 1)).years.map(&:label)).to eq([2020])
    expect(call(from: Date.new(2020, 1, 1)).overall.turns.count).to eq(4)
  end

  it "ends on the date asked for", :aggregate_failures do
    seed(Date.new(2019, 11, 1), Date.new(2020, 3, 4), turn: 1.01, other: 1.0)
    ending = call(from: Date.new(2020, 1, 1), to: Date.new(2020, 1, 31))

    expect(ending.years.map(&:label)).to eq([2020])
    expect(ending.overall).to have_attributes(turns: have_attributes(count: 4), others: have_attributes(count: 19))
  end

  it "waits for a finished month, and for the index", :aggregate_failures do
    expect(call).to be_nil

    seed(Date.new(2020, 1, 1), Date.new(2020, 1, 30), turn: 1.01, other: 1.0)
    expect(call).to be_nil
  end
end
