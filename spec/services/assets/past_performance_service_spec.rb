# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::PastPerformanceService do
  let(:stock) { create(:stock, symbol: "AAPL") }

  def day(date) = Date.iso8601(date)

  def seed(closes, asset = stock)
    closes = closes.transform_keys { |date| day(date) }
    seed_asset_values(asset, closes.keys) { |date, _i| { close: closes[date] } }
  end

  def call(from: nil, to: "2026-12-24", asset: stock)
    described_class.call(asset: asset, from: from && day(from), to: day(to))
  end

  describe "the two closes" do
    before { seed("2022-12-29" => 80, "2022-12-30" => 100, "2023-01-03" => 90, "2023-01-04" => 99, "2023-01-05" => 120) }

    it "are those of the two days, or the last ones before them", :aggregate_failures do
      expect(call(from: "2022-12-30", to: "2023-01-04")).to have_attributes(first: [day("2022-12-30"), 100], last: [day("2023-01-04"), 99], change: -1)
      expect(call(from: "2023-01-02", to: "2023-01-04")).to have_attributes(first: [day("2022-12-30"), 100], change: -1)
      expect(call(from: "2023-01-03", to: "2023-01-08")).to have_attributes(first: [day("2023-01-03"), 90], last: [day("2023-01-05"), 120])
    end

    it "run from our first close if no day is given, or an older one", :aggregate_failures do
      expect(call).to have_attributes(first: [day("2022-12-29"), 80], last: [day("2023-01-05"), 120], change: 50)
      expect(call(from: "1999-01-01")).to have_attributes(first: [day("2022-12-29"), 80])
    end

    it "measure a day alone from the close before it", :aggregate_failures do
      expect(call(from: "2023-01-04", to: "2023-01-04")).to have_attributes(first: [day("2023-01-03"), 90], last: [day("2023-01-04"), 99], change: 10)
      expect(call(from: "2023-01-05")).to have_attributes(first: [day("2023-01-04"), 99])
    end

    it "are missing in a period without a session, or outside our prices", :aggregate_failures do
      expect(call(from: "2022-12-31", to: "2023-01-01")).to be_nil
      expect(call(from: "2022-12-29", to: "2022-12-29")).to be_nil
      expect(call(from: "2020-01-01", to: "2021-01-01")).to be_nil
      expect(call(from: "2024-01-01")).to be_nil
      expect(call(asset: create(:stock))).to be_nil
    end

    it "leave out a close at zero, which nothing can be measured from" do
      seed({ "2023-01-03" => 0, "2023-01-04" => 10, "2023-01-05" => 20 }, other = create(:crypto))

      expect(call(asset: other)).to have_attributes(first: [day("2023-01-04"), 10], change: 100, lowest: [day("2023-01-04"), 10])
    end
  end

  it "gives a yearly rate from a year on", :aggregate_failures do
    seed("2020-01-02" => 100, "2020-12-31" => 200, "2021-01-04" => 150, "2021-12-31" => 220, "2024-01-02" => 1600)

    expect(call(to: "2020-12-31").swings.yearly).to be_nil
    expect(call(from: "2020-12-31", to: "2021-12-31").swings.yearly).to be_within(0.05).of(10)
    expect(call.swings.yearly).to be_within(0.05).of(100)
  end

  describe "the highest, the lowest and the largest fall" do
    it "are dated, with the day that the fall was made up", :aggregate_failures do
      seed("2023-01-02" => 60, "2023-01-03" => 100, "2023-01-04" => 80, "2023-01-05" => 90, "2023-01-06" => 70, "2023-01-09" => 99,
           "2023-01-10" => 100, "2023-01-11" => 130, "2023-01-12" => 110)

      expect(call).to have_attributes(highest: [day("2023-01-11"), 130], lowest: [day("2023-01-02"), 60])
      expect(call.swings.largest_fall).to have_attributes(change: -30, from: day("2023-01-03"), to: day("2023-01-06"), back_on: day("2023-01-10"))
      expect(call(to: "2023-01-09").swings.largest_fall).to have_attributes(change: -30, back_on: nil)
    end

    it "come with the best and the worst day, but over a hole in the history", :aggregate_failures do
      seed("2023-01-02" => 100, "2023-01-03" => 110, "2023-01-04" => 99, "2023-01-05" => 100, "2024-01-02" => 900, "2024-01-03" => 909)

      expect(call.swings).to have_attributes(best_day: [day("2023-01-03"), 10], worst_day: [day("2023-01-04"), -10])
      expect(call(from: "2023-01-03", to: "2023-01-03").swings).to have_attributes(best_day: nil, worst_day: nil)
    end

    it "have no fall while the price only rises" do
      seed("2023-01-02" => 60, "2023-01-03" => 60, "2023-01-04" => 80)

      expect(call.swings.largest_fall).to be_nil
    end
  end

  describe "the volatility" do
    # Up and down 1% by turns: a standard deviation of about 1% a day.
    def swing(asset, days:, from: day("2023-01-02"))
      seed_asset_values(asset, Array.new(days) { from + it }) { |_date, i| { close: i.odd? ? 101 : 100 } }
    end

    it "is the yearly rate of the daily changes, over the days a year has of them", :aggregate_failures do
      daily = Math.log(1.01) * Math.sqrt(20.0 / 19) * 100
      [stock, crypto = create(:crypto)].each { |asset| swing(asset, days: 21) }

      expect(call.swings.volatility).to be_within(1e-9).of(daily * Math.sqrt(252))
      expect(call(asset: crypto).swings.volatility).to be_within(1e-9).of(daily * Math.sqrt(365))
    end

    it "is counted around the usual change" do
      closes = Array.new(20) { it.even? ? 1.03 : 0.99 }.each_with_object([100.0]) { |change, days| days << (days.last * change) }
      seed_asset_values(stock, Array.new(21) { day("2023-01-02") + it }) { |_date, i| { close: closes[i] } }

      daily = (Math.log(1.03) - Math.log(0.99)) / 2 * Math.sqrt(20.0 / 19) * 100
      expect(call.swings.volatility).to be_within(0.001).of(daily * Math.sqrt(252))
    end

    it "needs twenty changes" do
      swing(stock, days: 20)

      expect(call.swings.volatility).to be_nil
    end

    it "leaves out the change over a hole in the history", :aggregate_failures do
      swing(stock, days: 21)
      without_hole = call.swings.volatility
      seed("2024-01-02" => 900)

      expect(call.swings.volatility).to eq(without_hole)
      expect(call.holes).to eq([[day("2023-01-22"), day("2024-01-02")]])
    end
  end

  it "starts at the next close where the day asked for is in a hole", :aggregate_failures do
    seed("2005-10-19" => 100, "2007-01-19" => 50, "2007-01-22" => 60)

    expect(call(from: "2006-06-30")).to have_attributes(first: [day("2007-01-19"), 50], change: 20, holes: [])
    expect(call(from: "2005-10-25").holes).to eq([[day("2005-10-19"), day("2007-01-19")]])
  end

  describe "the calendar years and months" do
    def years(...) = call(...).years.map { [it.first_day.year, it.change, it.up_to] }
    def months(...) = call(...).months.map { [it.first_day.strftime("%Y-%m"), it.change, it.up_to] }

    before do
      seed("2021-06-01" => 10, "2021-12-31" => 100, "2022-01-03" => 110, "2022-12-30" => 80, "2023-01-02" => 100, "2023-12-29" => 120,
           "2024-01-31" => 132, "2024-06-28" => 90)
    end

    it "are measured from the last close before them, and the last one says where it ends", :aggregate_failures do
      expect(years).to eq([[2022, -20, nil], [2023, 50, nil], [2024, -25, day("2024-06-28")]])
      expect(years(from: "2021-12-31", to: "2023-12-31")).to eq([[2022, -20, nil], [2023, 50, nil]])
      expect(years(from: "2022-01-01", to: "2022-12-30")).to eq([[2022, -20, nil]])
      expect(years(from: "2022-01-03", to: "2022-12-30")).to eq([[2022, -20, nil]])
    end

    it "leave out a year that began before the period, or without a close at its end", :aggregate_failures do
      expect(years(from: "2022-06-01", to: "2023-12-31")).to eq([[2023, 50, nil]])
      seed("2026-01-02" => 200, "2026-12-24" => 300)
      expect(years(from: "2023-12-31").map(&:first)).to eq([])
    end

    it "go down to the month for two years at most", :aggregate_failures do
      seed({ "2021-12-31" => 100, "2022-01-31" => 110, "2022-02-10" => 50, "2022-03-31" => 55, "2022-04-29" => 66, "2023-12-15" => 60 },
           other = create(:stock))

      expect(months(from: "2021-12-31", to: "2022-04-30", asset: other)).to eq([["2022-01", 10, nil], ["2022-04", 20, nil]])
      expect(months(from: "2021-12-31", to: "2022-02-28", asset: other)).to eq([["2022-01", 10, nil], ["2022-02", -54.545454545, day("2022-02-10")]])
      expect(months(from: "2021-12-31", to: "2023-12-31", asset: other).size).to eq(2)
    end

    it "stop at the year after two years to the day" do
      seed({ "2021-12-31" => 100, "2022-01-31" => 110, "2023-12-31" => 120, "2024-01-01" => 130 }, other = create(:crypto))

      expect([months(to: "2023-12-31", asset: other).size, months(asset: other).size]).to eq([1, 0])
    end

    it "count the weekend of a cryptocurrency, which trades every day", :aggregate_failures do
      seed({ "2023-11-30" => 100, "2023-12-01" => 110, "2023-12-30" => 120, "2023-12-31" => 150 }, coin = create(:crypto))

      expect(months(to: "2023-12-30", asset: coin)).to eq([["2023-12", 20, day("2023-12-30")]])
      expect(months(asset: coin)).to eq([["2023-12", 50, nil]])
    end

    it "use the official last close of a year that the source lacks" do
      seed({ "2014-12-31" => 4272.75, "2015-12-30" => 4677.14, "2016-12-30" => 4862.31 }, cac40 = create(:index, symbol: "^FCHI"))

      expect(call(asset: cac40).years.map { it.change.round(2) }).to eq([8.53, 4.86])
    end
  end

  it "measures a rate in points, which can't be compounded", :aggregate_failures do
    seed({ "2021-12-31" => -0.1, "2022-06-30" => 3.0, "2022-12-30" => 3.9 }, rate = create(:interest_rate, symbol: "^TNX"))
    result = call(asset: rate, from: "2021-12-31")

    expect(result.change).to be_within(1e-9).of(4.0)
    expect(result.years.sole.change).to be_within(1e-9).of(4.0)
    expect(result).to have_attributes(swings: nil, lowest: [day("2021-12-31"), -0.1])
  end
end
