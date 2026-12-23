# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comparisons::FiguresService do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2026, 12, 22) }
  let(:stock) { create(:stock, symbol: "STK") }
  let(:etf) { create(:etf, symbol: "FND") }

  before { travel_to(today) }

  def figures(*assets) = described_class.call(assets: assets)
  def changes(result, label) = result.windows.find { |window| window.label == label }.changes

  context "with an ETF a session behind the stock" do
    before do
      seed_closes(stock, from: Date.new(2020, 1, 2), to: Date.new(2026, 12, 21))
      seed_closes(etf, from: Date.new(2020, 1, 2), to: Date.new(2026, 12, 18), start: 50.0)
    end

    it "ends both columns at the newest session both have", :aggregate_failures do
      result = figures(stock, etf)

      expect(result.end_date).to eq(Date.new(2026, 12, 18))
      expect(result.sides.map(&:close)).to eq(
        [stock, etf].map { |asset| asset.asset_values.find_by(date: Date.new(2026, 12, 18)).close }
      )
      expect(Date.parse(result.chart_data[:labels].last)).to eq(Date.new(2026, 12, 18))
      expect(result.sides.map(&:last_date)).to eq([Date.new(2026, 12, 21), Date.new(2026, 12, 18)])
      expect(result.windows.map(&:year)).to all(be_nil)
    end

    it "measures the stock's week to that session, not to its own last close" do
      week_ago = stock.asset_values.find_by(date: Date.new(2026, 12, 15)).close
      shared_close = stock.asset_values.find_by(date: Date.new(2026, 12, 18)).close

      expect(changes(figures(stock, etf), "1W").first)
        .to be_within(1e-9).of(((shared_close - week_ago) / week_ago) * 100)
    end
  end

  context "with two assets that share their last session" do
    before do
      seed_closes(stock, from: Date.new(2019, 6, 3), to: Date.new(2026, 12, 21), step: 0.07)
      seed_closes(etf, from: Date.new(2020, 3, 2), to: Date.new(2026, 12, 21), start: 40.0, step: -0.004)
    end

    it "gives each the figures of its instrument page", :aggregate_failures do
      result = figures(stock, etf)

      [stock, etf].each_with_index do |asset, i|
        expect(result.windows.map { |window| window.changes[i] })
          .to eq(Assets::ReturnsStripService.call(asset: asset).pluck(:value))
        expect(result.sides[i].year_range.percent_below_high).to eq(Assets::YearRange.for(asset).percent_below_high)
      end
    end
  end

  context "with a new year that has no session yet" do
    let(:today) { Date.new(2027, 1, 2) }

    it "keeps the year of the newest session, like the instrument page", :aggregate_failures do
      [stock, etf].each { |asset| seed_closes(asset, from: Date.new(2025, 12, 1), to: Date.new(2026, 12, 31)) }

      result = figures(stock, etf)
      strip = Assets::ReturnsStripService.call(asset: stock).find { |cell| cell[:label] == "YTD" }
      expect(changes(result, "YTD")).to eq([strip[:value]] * 2).and all(be_positive)
      expect(result.windows.to_h { |window| [window.label, window.year] }.compact).to eq("YTD" => 2026)
      expect(result.gaps).to eq([:start])
    end
  end

  context "with a last shared session two years back" do
    let(:today) { Date.new(2028, 7, 3) }

    it "names the year that its year to date covers", :aggregate_failures do
      [stock, etf].each { |asset| seed_closes(asset, from: Date.new(2025, 12, 1), to: Date.new(2026, 3, 13)) }
      result = figures(stock, etf)

      expect(result.windows.to_h { |window| [window.label, window.year] }.compact).to eq("YTD" => 2026)
      expect(changes(result, "YTD")).to all(be_positive)
    end
  end

  context "with a stock younger than its partner" do
    before do
      seed_closes(etf, from: Date.new(2019, 1, 2), to: Date.new(2026, 12, 21))
      seed_closes(stock, from: Date.new(2024, 3, 8), to: Date.new(2026, 12, 21))
    end

    it "dashes both columns where the younger one has no close", :aggregate_failures do
      result = figures(etf, stock)

      expect(changes(result, "3Y")).to eq([nil, nil])
      expect(changes(result, "1Y")).to all(be_positive)
      expect(result.windows.filter_map(&:gap).uniq).to eq([:start])
      expect(result.later_start).to have_attributes(asset: stock, first_date: Date.new(2024, 3, 8))
    end

    it "starts the chart on the younger one's first session" do
      expect(figures(etf, stock).chart_data[:labels].first).to eq("2024-03-08")
    end
  end

  context "with a stock that stopped trading" do
    before do
      [stock, etf].each { |asset| seed_closes(asset, from: Date.new(2019, 1, 2), to: Date.new(2026, 3, 23)) }
      seed_closes(etf, from: Date.new(2026, 3, 24), to: Date.new(2026, 12, 21))
    end

    it "counts every period back from its last session", :aggregate_failures do
      result = figures(etf, stock)
      week_before = stock.asset_values.find_by(date: Date.new(2026, 3, 16)).close

      expect(result).to have_attributes(end_date: Date.new(2026, 3, 23), stale: true)
      expect(changes(result, "1W").last).to be_within(1e-9).of(((result.sides.last.close - week_before) / week_before) * 100)
    end
  end

  context "with a last shared session over a week old but still fresh" do
    before do
      seed_closes(stock, from: Date.new(2019, 1, 2), to: Date.new(2026, 12, 14))
      seed_closes(etf, from: Date.new(2019, 1, 2), to: Date.new(2026, 12, 14))
    end

    it "dashes the week, which starts after that session", :aggregate_failures do
      result = figures(stock, etf)

      expect(result.stale).to be(false)
      expect(result.windows.first).to have_attributes(label: "1W", changes: [nil, nil], gap: :end)
    end
  end

  context "with less than a year of prices before the shared session" do
    before do
      seed_closes(etf, from: Date.new(2019, 1, 2), to: Date.new(2026, 12, 21))
      seed_closes(stock, from: Date.new(2026, 2, 2), to: Date.new(2026, 12, 21))
    end

    it "names the one that leaves the 52-week distance blank" do
      expect(figures(etf, stock).year_range_gaps).to contain_exactly(have_attributes(asset: stock, year_range: :short))
    end
  end

  context "with a stock that closed under a cent during the year" do
    before do
      [stock, etf].each { |asset| seed_closes(asset, from: Date.new(2024, 1, 2), to: Date.new(2026, 12, 21)) }
    end

    def year_range_gaps_with_a_close_of(close)
      stock.asset_values.find_by!(date: Date.new(2026, 7, 10)).update!(close: close)
      figures(etf, stock).year_range_gaps
    end

    it "names it for its 52-week distance, which its instrument page leaves out too", :aggregate_failures do
      expect(year_range_gaps_with_a_close_of(0.0099)).to contain_exactly(have_attributes(asset: stock, year_range: :low))
      expect(year_range_gaps_with_a_close_of(0.01)).to be_empty
    end
  end

  context "with a break in the prices around the start of a period" do
    def three_months_after_a_break_of(days)
      [stock, etf].each do |asset|
        seed_closes(asset, from: Date.new(2025, 1, 2), to: Date.new(2026, 9, 18))
        seed_closes(asset, from: Date.new(2026, 9, 18) + days, to: Date.new(2026, 12, 21), start: 200.0)
      end
      figures(stock, etf).windows.find { |window| window.label == "3M" }
    end

    it "measures across ten days" do
      expect(three_months_after_a_break_of(10)).to have_attributes(changes: all(be_positive), gap: nil)
    end

    it "dashes both columns across eleven" do
      expect(three_months_after_a_break_of(11))
        .to have_attributes(changes: [nil, nil], gap: Date.new(2026, 9, 18)..Date.new(2026, 9, 29))
    end
  end

  context "with a stock whose prices have a hole of five weeks" do
    before do
      [stock, etf].each { |asset| seed_closes(asset, from: Date.new(2019, 1, 2), to: Date.new(2026, 7, 17)) }
      seed_closes(etf, from: Date.new(2026, 7, 20), to: Date.new(2026, 12, 21), start: 300.0)
      seed_asset_values(stock, [Date.new(2026, 8, 21)]) { { close: 150.0 } }
    end

    let(:result) { figures(stock, etf) }

    it "dashes both columns for the periods that begin in the hole", :aggregate_failures do
      hole = Date.new(2026, 7, 17)..Date.new(2026, 8, 21)

      expect(result.windows.first(2)).to all(have_attributes(changes: [nil, nil], gap: hole))
      expect(result.gaps).to eq([hole])
    end

    it "measures both columns of the other periods between the same two sessions" do
      start = Date.new(2026, 5, 22)
      expected = [stock, etf].map do |asset|
        from, to = [start, result.end_date].map { |date| asset.asset_values.find_by(date: date).close }
        ((to - from) / from) * 100
      end

      expect(changes(result, "3M").zip(expected)).to all(satisfy { |change, value| (change - value).abs < 1e-9 })
    end
  end

  context "with a last session that only one of the two has" do
    before do
      [stock, etf].each { |asset| seed_closes(asset, from: Date.new(2019, 1, 2), to: Date.new(2026, 7, 17)) }
      seed_asset_values(stock, [Date.new(2026, 8, 10)]) { { close: 200.0 } }
      seed_asset_values(etf, [Date.new(2026, 8, 21)]) { { close: 300.0 } }
    end

    it "ends both columns at the last session they share", :aggregate_failures do
      result = figures(stock, etf)

      expect(result.end_date).to eq(Date.new(2026, 7, 17))
      expect(result.sides.map(&:close)).to eq([stock, etf].map { |asset| asset.asset_values.find_by(date: result.end_date).close })
      expect(result.sides.map { |side| side.year_range.high }).to eq(result.sides.map(&:close))
    end
  end

  context "with no session in common" do
    before do
      seed_closes(etf, from: Date.new(2019, 1, 2), to: Date.new(2020, 12, 31))
      seed_closes(stock, from: Date.new(2021, 1, 4), to: Date.new(2026, 12, 21))
    end

    it "has no figures" do
      expect(figures(etf, stock)).to be_nil
    end
  end
end
