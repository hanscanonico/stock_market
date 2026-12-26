# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comparisons::FiguresService do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2026, 12, 22) }
  let(:stock) { create(:stock, symbol: "STK") }
  let(:etf) { create(:etf, symbol: "FND") }

  before { travel_to(today) }

  def figures(*assets) = described_class.call(assets: assets)
  def window(result, label) = result.windows.find { |window| window.label == label }
  def close_on(asset, date) = asset.asset_values.find_by(date: date).close
  def year_closes(asset, end_date) = asset.asset_values.where(date: (end_date - 365)..end_date).pluck(:close)

  context "with a hole of over a year around the five-year anchor" do
    before do
      [stock, etf].each do |asset|
        seed_closes(asset, from: Date.new(2019, 1, 2), to: Date.new(2021, 6, 30))
        seed_closes(asset, from: Date.new(2022, 9, 1), to: Date.new(2026, 12, 21), start: 200.0)
      end
    end

    it "dashes the five years for the hole between the sessions around it", :aggregate_failures do
      result = figures(stock, etf)

      expect(window(result, "5Y")).to have_attributes(changes: [nil, nil], gap: Date.new(2021, 6, 30)..Date.new(2022, 9, 1))
      expect(window(result, "3Y").changes).to all(be_positive)
    end
  end

  context "with a last shared session years before both last bars" do
    let(:end_date) { Date.new(2022, 6, 30) }

    before do
      [stock, etf].each { |asset| seed_closes(asset, from: Date.new(2016, 1, 4), to: end_date) }
      seed_closes(stock, from: Date.new(2022, 7, 1), to: Date.new(2026, 12, 21), start: 500.0)
      seed_asset_values(etf, (Date.new(2022, 7, 2)..Date.new(2026, 12, 19)).select(&:saturday?)) { { close: 900.0 } }
    end

    it "counts back from that session and keeps each asset's own span", :aggregate_failures do
      result = figures(stock, etf)

      expect(result).to have_attributes(end_date: end_date, stale: true)
      expect(result.sides.map(&:first_date)).to eq([Date.new(2016, 1, 4)] * 2)
      expect(result.sides.map(&:last_date)).to eq([Date.new(2026, 12, 21), Date.new(2026, 12, 19)])
      expect(result.chart_data[:labels].first).to eq("2017-06-30")
    end

    it "measures five years and the 52 weeks up to that session", :aggregate_failures do
      result = figures(stock, etf)
      start = Date.new(2017, 6, 30)

      expect(window(result, "5Y").changes.first)
        .to be_within(1e-9).of(((close_on(stock, end_date) - close_on(stock, start)) / close_on(stock, start)) * 100)
      expect(result.sides.map { |side| [side.year_range.low, side.year_range.high] })
        .to eq([stock, etf].map { |asset| year_closes(asset, end_date).minmax })
    end
  end

  context "with a bar every weekday and a last shared session days before today" do
    before do
      weekdays = (Date.new(2019, 1, 2)..Date.new(2026, 12, 18)).select(&:on_weekday?)
      [stock, etf].each { |asset| seed_asset_values(asset, weekdays) }
    end

    it "ends the lines of the chart at the change that the table gives for five years", :aggregate_failures do
      result = figures(stock, etf)
      ends = result.chart_data[:datasets].map { |line| line[:data].last }

      expect(result.chart_data[:labels].first).to eq(window(result, "5Y").from.iso8601)
      expect(ends).to match(window(result, "5Y").changes.map { |change| be_within(0.01).of(change) })
    end

    it "takes no session from a third asset" do
      [stock, create(:stock, symbol: "OTH")].each { |asset| seed_asset_values(asset, [Date.new(2026, 12, 21)]) }

      expect(figures(stock, etf).end_date).to eq(Date.new(2026, 12, 18))
    end
  end

  context "with an asset younger than five years" do
    before do
      seed_closes(etf, from: Date.new(2019, 1, 2), to: Date.new(2026, 12, 21))
      seed_closes(stock, from: Date.new(2023, 5, 5), to: Date.new(2026, 12, 21))
    end

    it "dashes the periods that begin before it and keeps the older one's first bar", :aggregate_failures do
      result = figures(etf, stock)

      expect(window(result, "5Y")).to have_attributes(changes: [nil, nil], gap: :start)
      expect(window(result, "3Y").changes).to all(be_positive)
      expect(result.sides.map(&:first_date)).to eq([Date.new(2019, 1, 2), Date.new(2023, 5, 5)])
      expect(result.chart_data[:labels].first).to eq("2023-05-05")
    end
  end

  context "with a partner that started a month ago" do
    before do
      seed_closes(etf, from: Date.new(2019, 1, 2), to: Date.new(2026, 12, 21))
      seed_closes(stock, from: Date.new(2026, 11, 20), to: Date.new(2026, 12, 21))
    end

    it "still gives the older one its range over the whole year", :aggregate_failures do
      result = figures(etf, stock)
      low, high = year_closes(etf, result.end_date).minmax

      expect(result.sides.first.year_range).to have_attributes(low: low, high: high)
      expect(result.year_range_gaps).to contain_exactly(have_attributes(asset: stock, year_range: :short))
    end
  end

  context "with prices over the same years but never on the same day" do
    before do
      seed_closes(etf, from: Date.new(2019, 1, 4), to: Date.new(2026, 12, 21))
      seed_asset_values(stock, (Date.new(2019, 1, 5)..Date.new(2026, 12, 19)).select(&:saturday?))
    end

    it "has no figures" do
      expect(figures(etf, stock)).to be_nil
    end
  end
end
