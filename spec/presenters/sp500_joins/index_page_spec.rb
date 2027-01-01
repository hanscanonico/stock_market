# frozen_string_literal: true

require "rails_helper"

RSpec.describe Sp500Joins::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  subject(:page) { described_class.build }

  before do
    travel_to(Time.utc(2026, 3, 2, 22))
    seed_sp500_joins
  end

  it "sets each period's new members beside the members already in, each new one weighing the same", :aggregate_failures do
    expect(page.horizons.map(&:key)).to eq([:before, 1, 6, 12])
    expect(page.horizon_of(:before)).to have_attributes(
      line: have_attributes(count: 1, rose: 1.0, middle: 1.98, ahead: 1.0), index: 1.02,
      earlier: have_attributes(count: 3, rose: 0.0, ahead: 0.0, middle: 1.0)
    )
    expect(page.horizon_of(12)).to have_attributes(line: have_attributes(rose: 0.0, ahead: 0.0), days: 1,
                                                   earlier: have_attributes(rose: 0.5, ahead: 0.5))
  end

  it "says what is missing and what comes next", :aggregate_failures do
    expect([page.missing, page.addition_count, page.spin_off_count]).to eq([{ "bought" => 1 }, 2, 1])
    expect(page.coming.map { [it.joined, it.left] }).to eq([%w[NEXT OLD1]])
    expect(page.name_of("NEXT")).to eq("Next Co")
  end

  it "gives no range from a single day of joining" do
    expect(page.gap_range).to be_nil
  end

  it "measures the day of the news and the newest class", :aggregate_failures do
    expect(page.news).to have_attributes(count: 1, mean: be_within(1e-9).of(1.1))
    expect(page.recent_news).to have_attributes(count: 1)
    expect(page.latest_class).to have_attributes(year: 2025, count: 1, ahead: 0)
  end

  context "with additions on several days" do
    # Days a week apart, one new member each: [beat the index, share of the members already in ahead, of those alike].
    let(:days) do
      [[true, 0.5, 0.6], [false, 0.5, 0.2], [true, 0.4, 0.9], [false, 0.6, 0.3], [false, 0.45, 0.5], [true, 0.55, 0.7],
       [false, 0.35, 0.4], [false, 0.65, 0.1], [true, 0.5, 0.8], [false, 0.52, 0.45], [true, 0.48, 0.35], [false, 0.3, 0.6]]
    end

    before do
      additions = days.each_with_index.map do |(ahead, _, _), i|
        day = Date.new(2020, 1, 6) + (7 * i)
        move = Sp500Joins::ResultsService::Move.new(from: day, to: day >> 12, stock: ahead ? 2.0 + i : 0.5, index: 1.0)
        Sp500Joins::ResultsService::Addition.new(change: Sp500::CHANGES.last, start: day, missing: nil, before: nil,
                                                 news: nil, after: { 12 => move }, so_far: move, chart: {})
      end
      members = ->(share) { Sp500Joins::ResultsService::Earlier.new(count: 400, rose: 0.5, ahead: share, middle: 1.1) }
      result = Sp500Joins::ResultsService::Result.new(
        additions: additions, newest: Date.new(2026, 2, 27),
        earlier: additions.zip(days).to_h { |found, (_, earlier, _)| [[found.start, found.start >> 12], members.call(earlier)] },
        alike: additions.zip(days).to_h { |found, (_, _, alike)| [[found.symbol, found.start], members.call(alike)] }
      )
      allow(Sp500Joins::ResultsService).to receive(:call).and_return(result)
    end

    it "draws the gap again day by day, the same each time", :aggregate_failures do
      expect(page.gap_range).to eq(described_class.build.gap_range)
      expect(page.gap_range.map { it.round(6) }).to eq([-29.416667, 17.916667])
      expect(page.gap_range(against: :alike).map { it.round(6) }).to eq([-25.416667, 11.666667])
    end

    it "sets the new members beside those already in that had risen as much" do
      expect(page.alike).to have_attributes(count: 12, ahead: be_within(1e-9).of(days.sum(&:third) / 12),
                                            middle: be_within(1e-9).of(1.1))
    end

    it "picks the new member furthest ahead after a year, and the newest class's best and worst", :aggregate_failures do
      expect(page.best.after[12].stock).to eq(12.0)
      expect(page.latest_class).to have_attributes(count: 12, ahead: 5, best: page.best)
      expect(page.latest_class.worst.so_far.stock).to eq(0.5)
    end

    context "with two days" do
      let(:days) { [[true, 0.5, 0.6], [false, 0.5, 0.2]] }

      it "gives a range already" do
        expect(page.gap_range).to be_present
      end
    end

    it "calls the alike members close, with a gap chance could close" do
      expect(page.alike_close?).to be(true)
    end

    context "with every alike member ahead and no new one" do
      let(:days) { [[false, 0.5, 1.0], [false, 0.5, 1.0], [false, 0.4, 1.0], [false, 0.6, 1.0]] }

      it "calls them apart" do
        expect(page.alike_close?).to be(false)
      end
    end
  end
end
