# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Calendar do
  describe ".window_for" do
    let(:date) { Date.new(2026, 6, 10) } # Wednesday

    it "returns a single-day window for :day" do
      expect(described_class.window_for(:day, date)).to eq(started_on: date, ends_on: date)
    end

    it "returns the ISO week window for :week (Mon–Sun)" do
      expect(described_class.window_for(:week, date)).to eq(
        started_on: Date.new(2026, 6, 8),
        ends_on: Date.new(2026, 6, 14)
      )
    end

    it "returns the calendar month window for :month" do
      expect(described_class.window_for(:month, date)).to eq(
        started_on: Date.new(2026, 6, 1),
        ends_on: Date.new(2026, 6, 30)
      )
    end

    it "returns the calendar year window for :year" do
      expect(described_class.window_for(:year, date)).to eq(
        started_on: Date.new(2026, 1, 1),
        ends_on: Date.new(2026, 12, 31)
      )
    end

    it "raises for an unknown horizon" do
      expect { described_class.window_for(:fortnight, date) }.to raise_error(ArgumentError, /unknown horizon/)
    end

    it "returns an open-ended window for :continuous" do
      expect(described_class.window_for(:continuous, date)).to eq(started_on: date, ends_on: nil)
    end
  end

  describe "continuous horizon" do
    let(:started) { Date.new(2026, 6, 1) }

    it "never ends" do
      expect(described_class.period_ended?(:continuous, started, started + 365)).to be false
    end

    it "rebalances daily after the open day" do
      expect(described_class.rebalance_due?(:continuous, started, started)).to be false
      expect(described_class.rebalance_due?(:continuous, started, started + 1)).to be true
    end
  end

  describe ".period_ended?" do
    context "with :day horizon" do
      it "is false on the same day" do
        d = Date.new(2026, 6, 10)
        expect(described_class.period_ended?(:day, d, d)).to be false
      end

      it "is true the following day" do
        d = Date.new(2026, 6, 10)
        expect(described_class.period_ended?(:day, d, d + 1)).to be true
      end
    end

    context "with :week horizon" do
      let(:monday) { Date.new(2026, 6, 8) }

      it "is false within the same ISO week" do
        expect(described_class.period_ended?(:week, monday, Date.new(2026, 6, 14))).to be false
      end

      it "is true on the Monday of the next week" do
        expect(described_class.period_ended?(:week, monday, Date.new(2026, 6, 15))).to be true
      end
    end

    context "with :month horizon" do
      let(:first) { Date.new(2026, 6, 1) }

      it "is false on the last day of the same month" do
        expect(described_class.period_ended?(:month, first, Date.new(2026, 6, 30))).to be false
      end

      it "is true on the first day of the next month" do
        expect(described_class.period_ended?(:month, first, Date.new(2026, 7, 1))).to be true
      end
    end

    context "with :year horizon" do
      let(:jan1) { Date.new(2026, 1, 1) }

      it "is false on Dec 31 of the same year" do
        expect(described_class.period_ended?(:year, jan1, Date.new(2026, 12, 31))).to be false
      end

      it "is true on Jan 1 of the following year" do
        expect(described_class.period_ended?(:year, jan1, Date.new(2027, 1, 1))).to be true
      end
    end
  end

  describe ".rebalance_due?" do
    context "with :day horizon" do
      it "is never due (one pick per round)" do
        d = Date.new(2026, 6, 10)
        expect(described_class.rebalance_due?(:day, d, d + 1)).to be false
      end
    end

    context "with :week horizon (daily evaluation)" do
      let(:started) { Date.new(2026, 6, 8) } # Monday

      it "is false on the open day itself" do
        expect(described_class.rebalance_due?(:week, started, started)).to be false
      end

      it "is true every subsequent day within the week" do
        (1..6).each do |offset|
          expect(described_class.rebalance_due?(:week, started, started + offset)).to(
            be(true), "expected true for day +#{offset}"
          )
        end
      end
    end

    context "with :month horizon (daily evaluation)" do
      let(:started) { Date.new(2026, 6, 1) }

      it "is false on the open day" do
        expect(described_class.rebalance_due?(:month, started, started)).to be false
      end

      it "is true every subsequent day" do
        (1..30).each do |offset|
          expect(described_class.rebalance_due?(:month, started, started + offset)).to(
            be(true), "expected true for day +#{offset}"
          )
        end
      end
    end

    context "with :year horizon (daily evaluation)" do
      let(:started) { Date.new(2026, 1, 1) }

      it "is false on the open day" do
        expect(described_class.rebalance_due?(:year, started, started)).to be false
      end

      it "is true on the day after open and mid-month days, not only the 1st" do
        expect(described_class.rebalance_due?(:year, started, Date.new(2026, 1, 2))).to be true
        expect(described_class.rebalance_due?(:year, started, Date.new(2026, 1, 15))).to be true
        expect(described_class.rebalance_due?(:year, started, Date.new(2026, 2, 1))).to be true
      end
    end
  end

  describe ".hysteresis_band" do
    it "is 0 for week and continuous (trade on any top_n change)" do
      expect(described_class.hysteresis_band(:week)).to eq(0)
      expect(described_class.hysteresis_band(:continuous)).to eq(0)
    end

    it "widens with horizon length" do
      expect(described_class.hysteresis_band(:month)).to eq(3)
      expect(described_class.hysteresis_band(:year)).to eq(5)
    end

    it "defaults to 0 for an unknown horizon" do
      expect(described_class.hysteresis_band(:fortnight)).to eq(0)
    end
  end
end
