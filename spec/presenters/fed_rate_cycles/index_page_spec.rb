# frozen_string_literal: true

require "rails_helper"

RSpec.describe FedRateCycles::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  let!(:dates) { seed_fed_market }

  def page = described_class.build

  it "answers at the longest horizon the latest turn reached, then a year later", :aggregate_failures do
    expect(page.latest.decision.date).to eq(dates[650])
    expect([page.reached, page.later]).to eq(%i[month year])
    expect([page.lower_at?(:month), page.alike(:month)]).to eq([true, 0])
  end

  it "counts the earlier turns on the latest one's side, whichever it is", :aggregate_failures do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5],
                        [dates[600], 1.25]])

    expect([page.kind, page.lower_at?(:month), page.alike(:month)]).to eq([:cut, false, 2])
    expect(page.row(:cut, :month).cases.total).to eq(2)
  end

  it "waits for the close of the turn's day, then for a session after it", :aggregate_failures do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates.last + 1, 1.5]])
    expect([page.current.date, page.pending?, page.started?, page.latest, page.reached]).to eq([dates.last + 1, true, false, nil, nil])

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates.last, 1.5]])
    expect([page.pending?, page.started?, page.latest.sessions]).to eq([false, false, 0])

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[-2], 1.5]])
    expect([page.pending?, page.started?]).to eq([false, true])
  end

  it "opens the chart on the kind of the turn under way, or on the first charted" do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5],
                        [dates[600], 1.25]])
    expect(page.opening_kind).to eq(:cut)

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5]])
    expect(page.opening_kind).to eq(:raised)

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5],
                        [dates.last + 1, 1.25]])
    expect(page.opening_kind).to eq(:cut)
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

  context "with a new turn before its first close" do
    let(:earlier) { [[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5]] }

    it "draws a new cut's kind with no line standing out, dated by the new cut", :aggregate_failures do
      stub_fed_decisions([*earlier, [dates.last + 1, 1.25]])

      expect([page.opening_kind, page.chart(:cut).chosen?, page.chart(:cut).other_count]).to eq([:cut, false, 2])
      expect([page.chart(:raised).chosen?, page.chart_day(:cut), page.chart_day(:raised)])
        .to eq([true, dates.last + 1, dates[200]])
    end

    it "draws a new rise's kind with no line standing out, dated by the new rise", :aggregate_failures do
      stub_fed_decisions([*earlier, [dates[250], 1.25], [dates.last + 1, 1.5]])

      expect([page.opening_kind, page.chart(:raised).chosen?, page.chart(:raised).other_count]).to eq([:raised, false, 2])
      expect([page.chart(:cut).chosen?, page.chart_day(:raised), page.chart_day(:cut)])
        .to eq([true, dates.last + 1, dates[250]])
    end

    it "charts its kind beside a single earlier turn" do
      stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates.last + 1, 1.25]])

      expect([page.charted, page.opening_kind]).to eq([%i[cut], :cut])
    end
  end

  it "names two lines of one year by their month too" do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[400], 1.5]])

    expect(page.chart(:cut).ends.map(&:name)).to contain_exactly("Mar 2020", "Aug 2020")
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

  context "with the index exactly where it started" do
    let!(:dates) do
      seed_sp500(Date.new(2020, 1, 6), *Array.new(FedTurnsStub::SESSIONS, 1000)).tap do |days|
        stub_fed_decisions([[days[10], 1.5], [days[50], 1.25], [days[100], 1.5], [days[150], 1.25], [days[200], 1.5]])
      end
    end

    it "counts no change on the lower side, as EventOutcome counts no rise", :aggregate_failures do
      expect([page.change_at(page.latest, :month), page.lower_at?(:month)]).to eq([0, true])
      expect(page.alike(:month)).to eq(page.row(:raised, :month).cases.total)
    end
  end
end
