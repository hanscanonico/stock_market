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

    context "with :week horizon (daily rebalance)" do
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

    context "with :month horizon (weekly rebalance every 7 days)" do
      let(:started) { Date.new(2026, 6, 1) }

      it "is false on the open day" do
        expect(described_class.rebalance_due?(:month, started, started)).to be false
      end

      it "is true on day 7" do
        expect(described_class.rebalance_due?(:month, started, started + 7)).to be true
      end

      it "is false on day 6" do
        expect(described_class.rebalance_due?(:month, started, started + 6)).to be false
      end

      it "is true on day 14" do
        expect(described_class.rebalance_due?(:month, started, started + 14)).to be true
      end
    end

    context "with :year horizon (monthly rebalance on the 1st)" do
      let(:started) { Date.new(2026, 1, 1) }

      it "is false on the open day" do
        expect(described_class.rebalance_due?(:year, started, started)).to be false
      end

      it "is true on Feb 1" do
        expect(described_class.rebalance_due?(:year, started, Date.new(2026, 2, 1))).to be true
      end

      it "is false on Jan 15" do
        expect(described_class.rebalance_due?(:year, started, Date.new(2026, 1, 15))).to be false
      end

      it "is true on each subsequent 1st of month" do
        (3..12).each do |month|
          expect(described_class.rebalance_due?(:year, started, Date.new(2026, month, 1))).to(
            be(true), "expected true for month #{month}"
          )
        end
      end
    end
  end
end
