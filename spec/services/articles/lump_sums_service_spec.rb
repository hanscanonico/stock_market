# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::LumpSumsService do
  subject(:result) { described_class.call(symbol: "^FCHI") }

  let(:index) { create(:index, symbol: "^FCHI") }

  # Closes on the first and the 20th of every month; the 20th never counts.
  def seed(closes, from: Date.new(2019, 1, 1))
    dates = closes.each_index.flat_map { |i| [from >> i, (from >> i) + 19] }
    seed_asset_values(index, dates) { |date, i| { close: date.day == 20 ? 1 : closes[i / 2] } }
  end

  it "compares both ways a month after the last part, from every starting month", :aggregate_failures do
    # From January 2019: 200 against (200 + 11 * 100) / 12. From February: 100 against 100, a tie.
    seed([50, 100, *([100] * 10), 100, 100])

    expect(result).to have_attributes(first_start: Date.new(2019, 1, 1), last_start: Date.new(2019, 2, 1))
    expect(result.overall).to have_attributes(ahead: 1, total: 2, share: 50)
    expect(result.median_lead).to be_within(0.001).of((200 - (1_300 / 12.0)) / 2)
  end

  it "counts each decade of starts apart, and finds the middle lead of an odd number", :aggregate_failures do
    # November 2019 loses, December 2019 ties, January 2020 is ahead.
    seed([200, *([100] * 12), 200, 200], from: Date.new(2019, 11, 1))

    expect(result.decades.transform_values(&:to_h)).to eq(2010 => { ahead: 0, total: 2 }, 2020 => { ahead: 1, total: 1 })
    expect(result.median_lead).to eq(0)
  end

  it "gives the median lead of the starts of each whole year", :aggregate_failures do
    # Each start of 2019 is worth twice its price at the end of its parts. December 2018 and January 2020 stand alone.
    seed([100, *([100] * 12), *([200] * 14)], from: Date.new(2018, 12, 1))
    leads = (1..12).map { |parts| (100 * 2.0) - ((((13 - parts) * 200) + ((parts - 1) * 100)) / 12.0) }

    expect(result.years.keys).to eq([2019])
    expect(result.years[2019]).to be_within(0.001).of(leads.sort[5, 2].sum / 2)
    expect(result.chart.values).to eq(2019 => [result.years[2019]])
  end

  it "counts a flat index as a tie, whatever the rounding of its price" do
    seed([2.75] * 13)

    expect(result.overall.to_h).to eq(ahead: 0, total: 1)
  end

  it "starts in the first month whose first ten days have a close", :aggregate_failures do
    seed([100] * 13, from: Date.new(2019, 2, 1))
    seed_asset_values(index, [Date.new(2019, 1, 11)]) { |_date, _i| { close: 100 } }
    expect(result.first_start).to eq(Date.new(2019, 2, 1))

    seed_asset_values(index, [Date.new(2019, 1, 10)]) { |_date, _i| { close: 100 } }
    expect(described_class.call(symbol: "^FCHI").first_start).to eq(Date.new(2019, 1, 10))
  end

  it "starts again after a hole in the history" do
    seed([100] * 20)
    index.asset_values.where(date: Date.new(2019, 3, 1)..Date.new(2019, 4, 30)).delete_all

    expect([result.first_start, result.overall.total]).to eq([Date.new(2019, 5, 1), 4])
  end

  it "has nothing to show without the index or thirteen months of prices", :aggregate_failures do
    expect(described_class.call(symbol: "^FCHI")).to be_nil
    seed([100] * 12)
    expect(described_class.call(symbol: "^FCHI")).to be_nil
  end
end
