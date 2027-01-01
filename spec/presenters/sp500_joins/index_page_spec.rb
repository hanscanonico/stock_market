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

  it "keeps a change among the next ones on its day, until the closes of that day are stored", :aggregate_failures do
    travel_to(Time.utc(2026, 3, 9, 15))
    expect(page.coming.map(&:joined)).to eq(["NEXT"])

    create(:stock_value, asset: Asset.find_by(symbol: "SPY"), date: Date.new(2026, 3, 9), close: 110)
    expect(described_class.build.coming).to be_empty
  end

  it "gives no range from a single day of joining" do
    expect(page.gap_range).to be_nil
  end

  it "measures the day of the news and the newest class", :aggregate_failures do
    expect(page.news).to have_attributes(count: 1, mean: be_within(1e-9).of(1.1))
    expect(page.recent_news).to have_attributes(count: 1)
    stub_const("#{described_class}::NEWS_SINCE", 2025)
    expect(described_class.build.recent_news).to have_attributes(count: 1)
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

    it "reads the gap to the members that had risen as much by the rules fixed beforehand", :aggregate_failures do
      expect([page.horizon_of(12).line.ahead, page.horizon_of(12).earlier.ahead].map { (it * 100).round }).to eq([42, 48])
      expect([page.alike_explains, page.alike_chance]).to eq(%i[none within])
    end

    context "with those that had risen as much between the two lines" do
      let(:days) { super().map { |ahead, earlier, _| [ahead, earlier, 0.45] } }

      it "says they share part of the gap" do
        expect(page.alike_explains).to eq(:part)
      end
    end

    context "with those that had risen as much level with the members already in once rounded" do
      let(:days) { super().map { |ahead, earlier, _| [ahead, earlier, 0.476] } }

      it "says they share none of the gap" do
        expect(page.alike_explains).to eq(:none)
      end
    end

    context "with new members ahead of those already in" do
      let(:days) { [[true, 0.5, 0.6], [true, 0.5, 0.2]] }

      it "finds no gap to share" do
        expect(page.alike_explains).to be_nil
      end
    end

    context "with a single day" do
      let(:days) { [[true, 0.5, 0.6]] }

      it "gives chance no reading" do
        expect(page.alike_chance).to be_nil
      end
    end
  end

  it "says how much of the gap those that had risen as much share, in whole points as shown" do
    expect([[40, 42], [42, 42], [43, 42], [47, 42], [48, 42], [49, 42], [45, 50], [45, 48]].map { |alike, new| described_class.explains(new, alike, 48) })
      .to eq([:all, :all, :part, :part, :none, :none, nil, nil])
  end

  it "reads a range in whole points as holding 0, ending on it, or lying to one side" do
    expect([[-9, 1], [-9, 0], [0, 5], [-9, -1], [1, 5]].map { described_class.chance(*it) })
      .to eq(%i[within edge edge beyond beyond])
  end

  context "with classes of three years" do
    before do
      additions = [2023, 2025, 2024].each_with_index.map do |year, i|
        day = Date.new(year, 3, 18)
        move = Sp500Joins::ResultsService::Move.new(from: day - 3, to: Date.new(2026, 2, 27), stock: 1.0 + i, index: 1.5)
        Sp500Joins::ResultsService::Addition.new(change: Sp500::CHANGES.last.with(date: day), start: day - 3, missing: nil,
                                                 before: nil, news: nil, after: {}, so_far: move, chart: {})
      end
      result = Sp500Joins::ResultsService::Result.new(additions: additions, newest: Date.new(2026, 2, 27), earlier: {},
                                                      alike: {})
      allow(Sp500Joins::ResultsService).to receive(:call).and_return(result)
    end

    it "takes the newest year as the latest class, wherever it lies in the list" do
      expect(page.latest_class).to have_attributes(year: 2025, count: 1, ahead: 1,
                                                   best: have_attributes(start: Date.new(2025, 3, 15)))
    end
  end
end
