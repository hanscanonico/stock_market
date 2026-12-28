# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Calendar do
  describe ".window_for" do
    let(:date) { Date.new(2026, 6, 10) } # Wednesday

    it "returns the ISO week window for :week (Mon–Sun)" do
      expect(described_class.window_for(:week, date)).to eq(
        started_on: Date.new(2026, 6, 8), ends_on: Date.new(2026, 6, 14)
      )
    end

    it "returns a two-week block counted from the 2024-01-01 epoch for :two_weeks" do
      expect(described_class.window_for(:two_weeks, date)).to eq(
        started_on: Date.new(2026, 6, 1), ends_on: Date.new(2026, 6, 14)
      )
    end

    it "returns a three-week block counted from the 2024-01-01 epoch for :three_weeks" do
      expect(described_class.window_for(:three_weeks, date)).to eq(
        started_on: Date.new(2026, 6, 1), ends_on: Date.new(2026, 6, 21)
      )
    end

    it "returns the calendar month window for :month" do
      expect(described_class.window_for(:month, date)).to eq(
        started_on: Date.new(2026, 6, 1), ends_on: Date.new(2026, 6, 30)
      )
    end

    it "returns the two-month block (May–Jun) for :two_months" do
      expect(described_class.window_for(:two_months, date)).to eq(
        started_on: Date.new(2026, 5, 1), ends_on: Date.new(2026, 6, 30)
      )
    end

    it "returns the calendar year window for :year" do
      expect(described_class.window_for(:year, date)).to eq(
        started_on: Date.new(2026, 1, 1), ends_on: Date.new(2026, 12, 31)
      )
    end

    it "returns an open-ended window for :continuous" do
      expect(described_class.window_for(:continuous, date)).to eq(started_on: date, ends_on: nil)
    end

    it "raises for the retired :day horizon" do
      expect { described_class.window_for(:day, date) }.to raise_error(ArgumentError, /unknown horizon/)
    end

    it "tiles every multi-week horizon without gaps across a year boundary" do
      %i[two_weeks three_weeks].each do |horizon|
        first = described_class.window_for(horizon, Date.new(2026, 12, 20))
        following = described_class.window_for(horizon, first[:ends_on] + 1)
        expect(following[:started_on]).to eq(first[:ends_on] + 1)
      end
    end
  end

  describe ".one_round_after" do
    let(:date) { Date.new(2026, 1, 31) }

    it "adds whole weeks or months" do
      aggregate_failures do
        expect(described_class.one_round_after(:week, date)).to eq(Date.new(2026, 2, 7))
        expect(described_class.one_round_after(:two_weeks, date)).to eq(Date.new(2026, 2, 14))
        expect(described_class.one_round_after(:three_weeks, date)).to eq(Date.new(2026, 2, 21))
        expect(described_class.one_round_after(:month, date)).to eq(Date.new(2026, 2, 28))
        expect(described_class.one_round_after(:two_months, date)).to eq(Date.new(2026, 3, 31))
        expect(described_class.one_round_after(:year, date)).to eq(Date.new(2027, 1, 31))
      end
    end
  end

  describe ".period_ended?" do
    it "never ends a :continuous round" do
      started = Date.new(2026, 6, 1)
      expect(described_class.period_ended?(:continuous, started, started + 365)).to be false
    end

    {
      week: [Date.new(2026, 6, 10), Date.new(2026, 6, 14), Date.new(2026, 6, 15)],
      two_weeks: [Date.new(2026, 6, 10), Date.new(2026, 6, 14), Date.new(2026, 6, 15)],
      three_weeks: [Date.new(2026, 6, 10), Date.new(2026, 6, 21), Date.new(2026, 6, 22)],
      month: [Date.new(2026, 6, 10), Date.new(2026, 6, 30), Date.new(2026, 7, 1)],
      two_months: [Date.new(2026, 5, 20), Date.new(2026, 6, 30), Date.new(2026, 7, 1)],
      year: [Date.new(2026, 3, 1), Date.new(2026, 12, 31), Date.new(2027, 1, 1)]
    }.each do |horizon, (started, last_day, next_block)|
      context "with :#{horizon} horizon" do
        it "is false on the last day of the round's block" do
          expect(described_class.period_ended?(horizon, started, last_day)).to be false
        end

        it "is true on the first day of the next block" do
          expect(described_class.period_ended?(horizon, started, next_block)).to be true
        end
      end
    end
  end

  describe ".rebalance_due?" do
    let(:started) { Date.new(2026, 6, 8) }

    it "is false on the open day itself" do
      expect(described_class.rebalance_due?(:two_weeks, started, started)).to be false
    end

    it "is true every later day of the round" do
      (1..13).each do |offset|
        expect(described_class.rebalance_due?(:two_weeks, started, started + offset)).to(
          be(true), "expected true for day +#{offset}"
        )
      end
    end

    it "rebalances a :continuous round daily after the open day" do
      expect(described_class.rebalance_due?(:continuous, started, started + 1)).to be true
    end
  end

  describe ".spans_between" do
    def between(unit, count, from, to)
      described_class.spans_between(described_class::Span.new(unit, count), Date.iso8601(from), Date.iso8601(to))
    end

    it "counts whole months from day to day, a short one ending on its last day", :aggregate_failures do
      expect(between(:month, 1, "2026-01-15", "2026-02-14")).to eq(0)
      expect(between(:month, 1, "2026-01-15", "2026-02-15")).to eq(1)
      expect(between(:month, 1, "2025-10-31", "2026-02-28")).to eq(4)
      expect(between(:month, 3, "2025-10-31", "2026-04-29")).to eq(1)
      expect(between(:month, 3, "2025-10-31", "2026-04-30")).to eq(2)
    end

    it "counts whole weeks" do
      expect(%w[2026-01-20 2026-01-21 2026-01-28].map { |day| between(:week, 1, "2026-01-14", day) }).to eq([0, 1, 2])
    end
  end

  describe ".hysteresis_band" do
    it "is 0 for week and continuous (trade on any top_n change)" do
      expect(described_class.hysteresis_band(:week)).to eq(0)
      expect(described_class.hysteresis_band(:continuous)).to eq(0)
    end

    it "widens with horizon length" do
      bands = %i[week two_weeks three_weeks month two_months year].map { |h| described_class.hysteresis_band(h) }
      expect(bands).to eq([0, 1, 2, 3, 4, 5])
    end

    it "defaults to 0 for an unknown horizon" do
      expect(described_class.hysteresis_band(:fortnight)).to eq(0)
    end
  end
end
