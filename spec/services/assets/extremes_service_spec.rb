# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ExtremesService do
  def seed(closes)
    seed_asset_values(create(:index, symbol: "^GSPC"), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def result(from: nil) = described_class.call(symbol: "^GSPC", from: from)
  def moves(list) = list.map { |move| [move.date.iso8601, move.change.round(2)] }

  # Two weeks of December 2025, then the first days of January 2026: +10%, -20%, flat, +25%, then -10%, +5%, +10%.
  let(:closes) do
    { "2025-12-18" => 100, "2025-12-19" => 110, "2025-12-22" => 88, "2025-12-23" => 88, "2025-12-26" => 110,
      "2025-12-31" => 99, "2026-01-02" => 103.95, "2026-01-05" => 114.345 }.transform_keys { |date| Date.iso8601(date) }
  end

  it "ranks days from close to close and leaves out a day without change", :aggregate_failures do
    seed(closes)
    days = result.periods.fetch(:day)

    expect(moves(days.worst)).to eq([["2025-12-22", -20.0], ["2025-12-31", -10.0]])
    expect(moves(days.best)).to eq([["2025-12-26", 25.0], ["2025-12-19", 10.0], ["2026-01-05", 10.0], ["2026-01-02", 5.0]])
  end

  it "ranks weeks by their last closes and waits for the newest to end", :aggregate_failures do
    seed(closes)
    weeks = result.periods.fetch(:week)

    expect(moves(weeks.worst)).to eq([["2026-01-02", -5.5]])
    expect(weeks.best).to be_empty
  end

  it "ranks a month and a year from their last session on", :aggregate_failures do
    month_ends = (0..12).map { |months| (Date.new(2023, 12, 1) >> months).end_of_month }
    seed(month_ends.index_with(100).merge(Date.new(2024, 11, 30) => 150, Date.new(2024, 12, 31) => 120, Date.new(2025, 1, 30) => 60))
    expect(moves(result.periods.fetch(:year).best)).to eq([["2024-12-31", 20.0]])
    expect(moves(result.periods.fetch(:month).worst)).to eq([["2024-12-31", -20.0]])

    seed_asset_values(Asset.find_by!(symbol: "^GSPC"), [Date.new(2025, 1, 31)]) { { open: 60, close: 60 } }
    expect(moves(result.periods.fetch(:month).worst)).to eq([["2025-01-31", -50.0], ["2024-12-31", -20.0]])
  end

  it "measures a year from the official close of a last session that the price source lacks" do
    stub_const("OfficialYearEnds::CLOSES", "^GSPC" => { Date.new(2024, 12, 31) => 80 })
    seed((0..13).map { |months| (Date.new(2024, 11, 1) >> months).end_of_month }.index_with(100)
                .except(Date.new(2024, 12, 31)).merge(Date.new(2023, 12, 29) => 100, Date.new(2024, 1, 20) => 100,
                                                      Date.new(2024, 12, 30) => 100, Date.new(2026, 1, 2) => 100))

    expect(moves(result.periods.fetch(:year).best)).to eq([["2025-12-31", 25.0]])
  end

  it "keeps ten of each" do
    dates = (Date.new(2025, 1, 1)..Date.new(2025, 3, 1)).to_a
    seed(dates.each_with_index.to_h { |date, index| [date, index.even? ? 100 : 101 + index] })

    expect(result.periods.fetch(:day).to_h.transform_values(&:size)).to eq(worst: 10, best: 10)
  end

  it "counts the best days within 30 days of one of the worst, once there are ten of each", :aggregate_failures do
    changes = ([1] * 3) + ([-1] * 10) + ([0] * 24) + ([1] * 7)
    closes = changes.each_with_object([1000]) { |change, list| list << (list.last + change) }
    dates = closes.each_index.map { |index| Date.new(2025, 1, 1) + index }
    seed(dates.zip(closes).to_h)

    expect(result.rebounds).to eq(3 + 6)
    expect(result(from: Date.new(2025, 1, 6)).rebounds).to be_nil
  end

  it "looks back twelve months for the latest extremes" do
    seed({ "2025-02-03" => 100, "2025-02-04" => 50, "2025-02-05" => 45, "2025-02-20" => 51, "2025-03-10" => 50, "2025-04-01" => 52, "2025-04-20" => 52,
           "2025-05-10" => 52, "2025-06-01" => 52, "2025-06-20" => 52, "2025-07-10" => 52, "2025-08-01" => 52, "2025-08-20" => 52,
           "2025-09-10" => 52, "2025-10-01" => 52, "2025-10-20" => 52, "2025-11-10" => 52, "2025-12-01" => 52, "2025-12-20" => 52,
           "2026-01-10" => 52, "2026-02-04" => 52 }.transform_keys { |date| Date.iso8601(date) })

    expect(result.past_year.to_h.transform_values { |moves| moves.first.date.iso8601 }).to eq(worst: "2025-02-05", best: "2025-02-20")
  end

  it "ranks the days of each calendar year, the first measured from the year before's last close" do
    seed(closes)

    expect(result.years.transform_values { |days| days.to_h.transform_values { moves(it) } }).to eq(
      2025 => { worst: [["2025-12-22", -20.0], ["2025-12-31", -10.0]], best: [["2025-12-26", 25.0], ["2025-12-19", 10.0]] },
      2026 => { worst: [], best: [["2026-01-05", 10.0], ["2026-01-02", 5.0]] }
    )
  end

  it "starts after the last hole in the history" do
    seed(closes.merge(Date.new(2025, 10, 1) => 500, Date.new(2025, 11, 10) => 50))

    expect(result.first_date).to eq(Date.new(2025, 12, 18))
  end

  it "starts where it is told to" do
    seed(closes)

    expect(result(from: Date.new(2025, 12, 23))).to have_attributes(first_date: Date.new(2025, 12, 23), last_date: Date.new(2026, 1, 5))
  end

  it "has nothing for an index without two closes", :aggregate_failures do
    expect(result).to be_nil
    seed(closes.first(1).to_h)
    expect(result).to be_nil
  end

  describe "the place of a new day" do
    # Falls of 20% down to 11%, and a single rise.
    let(:extremes) do
      falls = (11..20).to_a.reverse.map { |percent| described_class::Move.new(date: Date.new(2020, 1, percent), change: -percent.to_f) }
      described_class::Extremes.new(worst: falls, best: [described_class::Move.new(date: Date.new(2020, 2, 3), change: 5.0)])
    end

    it "comes after the days that it equals", :aggregate_failures do
      expect(extremes.rank_of(-15.0)).to eq([:worst, 7])
      expect(extremes.rank_of(5.0)).to eq([:best, 2])
    end

    it "goes down to the tenth and no further", :aggregate_failures do
      expect(extremes.rank_of(-11.1)).to eq([:worst, 10])
      expect(extremes.rank_of(-11.0)).to be_nil
    end
  end
end
