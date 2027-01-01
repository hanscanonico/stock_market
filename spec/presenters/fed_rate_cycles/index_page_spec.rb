# frozen_string_literal: true

require "rails_helper"

RSpec.describe FedRateCycles::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  let!(:dates) { seed_fed_market }

  def page = described_class.build

  it "answers at the longest horizon the latest turn reached, then a year later", :aggregate_failures do
    expect(page.latest.decision.date).to eq(dates[650])
    expect([page.reached, page.later]).to eq(%i[month year])
    expect(page.alike(:month)).to eq(1)
  end

  it "counts the turns on the latest one's side, whichever it is" do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5],
                        [dates[600], 1.25]])

    expect([page.latest.kind, page.alike(:month), page.row(:cut, :month).cases.total]).to eq([:cut, 3, 3])
  end

  it "has no horizon before a month, and looks two years on once a year has passed", :aggregate_failures do
    earlier = [[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25]]
    stub_fed_decisions([*earlier, [dates[690], 1.5]])
    expect([page.reached, page.later]).to eq([nil, :year])

    stub_fed_decisions([*earlier, [dates[400], 1.5]])
    expect([page.reached, page.later]).to eq(%i[year two_years])

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5]])
    expect([page.reached, page.later]).to eq([:two_years, nil])
  end

  it "draws each kind with its latest turn chosen, named by year", :aggregate_failures do
    chart = page.chart(:raised)

    expect(chart.others.size).to eq(1)
    expect(page.chart(:cut).ends.map { [it.name, it.chosen] }).to eq([[dates[50].year.to_s, false]])
  end

  it "lists each kind with a turn, and charts those with an earlier one too", :aggregate_failures do
    expect([page.kinds, page.charted]).to eq([%i[raised cut], %i[raised cut]])

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.75]])
    expect([page.kinds, page.charted]).to eq([%i[raised cut], []])

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.0]])
    expect([page.kinds, page.charted]).to eq([%i[cut], []])
  end

  it "gives the rate now, and the decisions taken but not entered", :aggregate_failures do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[650], 1.5], [dates[690], nil], [dates.last + 30, nil]])
    travel_to(dates.last + 30)

    expect(page.last_change).to have_attributes(date: dates[650], rate: 1.5)
    expect(page.missing.map(&:date)).to eq([dates[690]])
  end

  it "dates the first change, the first turn and each kind's first and latest", :aggregate_failures do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[300], 1.5], [dates[400], 1.25], [dates[650], 1.5]])

    expect([page.first_change.date, page.first_turn.date]).to eq([dates[10], dates[50]])
    expect([page.first_year(:raised), page.last_decision(:raised)]).to eq([dates[300].year, dates[650]])
    expect([page.first_year(:cut), page.last_decision(:cut)]).to eq([dates[50].year, dates[400]])
  end
end
