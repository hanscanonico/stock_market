# frozen_string_literal: true

require "rails_helper"

RSpec.describe SessionWindow do
  def days_of(window) = [window.day_before, window.first_day, window.last_day].map(&:iso8601)
  def rally(symbol, day) = described_class.year_end_rally(symbol, Date.iso8601(day))

  it "takes the last five sessions of December and the first two of January", :aggregate_failures do
    winter = %w[2026-12-23 2026-12-24 2027-01-05]

    expect(days_of(rally("^GSPC", "2026-12-10"))).to eq(winter)
    expect(days_of(rally("^FCHI", "2027-01-20"))).to eq(winter)
  end

  it "takes the first sessions of the year" do
    window = described_class.start_of_year("^GSPC", Date.new(2026, 12, 31), sessions: 5)

    expect(days_of(window)).to eq(%w[2026-12-31 2027-01-04 2027-01-08])
  end

  it "counts the days off of each exchange" do
    # New York is closed on Friday, December 24, 2027.
    expect(rally("^GSPC", "2027-12-01").first_day).to eq(Date.new(2027, 12, 27))
  end

  it "takes the turn of the month under way, or else the next one", :aggregate_failures do
    turn = %w[2026-12-30 2026-12-31 2027-01-06]
    turns = %w[2026-12-03 2026-12-30 2027-01-05].map { |day| described_class.month_turn("^GSPC", Date.iso8601(day)) }

    expect(turns.map { |window| days_of(window) }).to eq([turn] * 3)
    expect(days_of(described_class.month_turn("^GSPC", Date.new(2027, 1, 6)))).to eq(%w[2027-01-28 2027-01-29 2027-02-03])
    expect(described_class.month_turn("^FCHI", Date.new(2027, 12, 6))).to be_nil
  end

  it "has nothing to say out of the winter, past the known calendar or of another symbol", :aggregate_failures do
    expect(rally("^GSPC", "2026-11-30")).to be_nil
    expect(rally("^FCHI", "2027-12-30")).to be_nil
    expect(rally("^GDAXI", "2026-12-30")).to be_nil
  end

  describe "#under_way" do
    let(:window) { rally("^GSPC", "2026-12-10") }

    def under_way(closes) = window.under_way(closes.map { |day, close| [Date.iso8601(day), close] })

    it "runs from the eve of the first session to the eve of the last one", :aggregate_failures do
      expect(under_way("2026-12-22" => 90.0)).to be_nil
      expect(under_way("2026-12-23" => 100.0)).to have_attributes(change: 0, first_day: window.first_day, last_day: window.last_day)
      expect(under_way("2026-12-23" => 100.0, "2027-01-04" => 103.0).change).to be_within(0.01).of(3)
      expect(under_way("2026-12-23" => 100.0, "2027-01-05" => 103.0)).to be_nil
    end

    it "is unknown without the close before it" do
      expect(under_way("2026-12-22" => 100.0, "2026-12-28" => 103.0)).to be_nil
    end
  end
end
