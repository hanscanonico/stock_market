# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::MissedBestDaysService do
  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:as_of) { Date.new(2026, 1, 2) }
  let(:dates) { (as_of.years_ago(1)..as_of).select(&:on_weekday?) }
  let(:closes) do
    # Flat at 100, one +10% session and one +5% session, everything else unchanged.
    dates.each_with_index.to_h do |date, i|
      [date, if i < 50 then 100.0
             elsif i < 100 then 110.0
             else 115.5
             end]
    end
  end

  before { seed_asset_values(index, dates) { |date| { close: closes.fetch(date) } } }

  def call(**)
    described_class.call(symbol: "^TEST", years: 1, missed: [1, 2], amount: 1_000, **)
  end

  it "compares staying invested with missing the best sessions" do
    rows = call.rows

    expect(rows.map(&:missed)).to eq([0, 1, 2])
    expect(rows.map { |row| row.final_value.round(2) }).to eq([1155.0, 1050.0, 1000.0])
  end

  context "with a window of two years" do
    let(:dates) { (as_of.years_ago(2)..as_of).select(&:on_weekday?) }

    it "gives each scenario's growth per year" do
      # Growths of 1.155, 1.05 and 1 over the two years.
      expect(call(years: 2).rows.map { |row| row.annualized.round(2) }).to eq([7.47, 2.47, 0.0])
    end
  end

  context "with a window longer than the history" do
    it "returns nil" do
      expect(described_class.call(symbol: "^TEST", years: 5)).to be_nil
    end
  end

  context "with a hole in the window" do
    before { Assets::Value.where(asset: index, date: dates[60]..dates[110]).delete_all }

    it "refuses to read the gap as a single session" do
      expect(call).to be_nil
    end
  end
end
