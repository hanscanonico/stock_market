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
    before do
      moves = [[true, 0.5], [false, 0.5], [true, 0.4], [false, 0.6]].each_with_index.map do |(ahead, earlier), i|
        day = Date.new(2020, 1, 6) + (7 * i)
        move = Sp500Joins::ResultsService::Move.new(from: day, to: day >> 12, stock: ahead ? 2.0 : 0.5, index: 1.0)
        [move, Sp500Joins::ResultsService::Earlier.new(count: 400, rose: 0.5, ahead: earlier, middle: 1.1)]
      end
      additions = moves.map do |move, _|
        Sp500Joins::ResultsService::Addition.new(change: Sp500::CHANGES.last, start: move.from, missing: nil, before: nil,
                                                 news: nil, after: { 12 => move }, so_far: move, chart: {})
      end
      result = Sp500Joins::ResultsService::Result.new(additions: additions, newest: Date.new(2026, 2, 27),
                                                      earlier: moves.to_h { |move, earlier| [[move.from, move.to], earlier] })
      allow(Sp500Joins::ResultsService).to receive(:call).and_return(result)
    end

    it "draws the gap again day by day, the same each time" do
      expect(page.gap_range).to eq(described_class.build.gap_range).and(all(be_between(-60, 60)))
    end
  end
end
