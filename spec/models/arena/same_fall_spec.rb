# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SameFall do
  def series(*values, from: Date.new(2026, 1, 5))
    values.each_with_index.map { |value, day| [(from + day).iso8601, value] }
  end

  describe "#mix" do
    it "holds the share of the benchmark that falls as much as the strategy, the rest in cash", :aggregate_failures do
      mix = described_class.new(fall_pct: -20.0, benchmark: series(100_000, 50_000, 60_000)).mix

      expect(mix.share_pct).to be_within(0.001).of(40)
      expect(mix.final_value).to be_within(1).of(84_000) # 40% of 60,000 and 60,000 in cash
      expect(mix.max_drawdown).to eq(-20.0)
    end

    it "brings the mix back to its share at the first close of each year" do
      benchmark = [["2025-12-30", 100_000], ["2025-12-31", 100_000], ["2026-01-02", 50_000], ["2026-01-05", 100_000]]

      mix = described_class.new(fall_pct: -25.0, benchmark: benchmark).mix

      # 75,000 on January 2, split in two halves again; the half in the benchmark doubles.
      expect([mix.share_pct.round(2), mix.final_value.round]).to eq([50, 112_500])
    end

    it "matches a fall on the last day" do
      mix = described_class.new(fall_pct: -25.0, benchmark: series(100_000, 120_000, 60_000)).mix

      expect([mix.share_pct.round(2), mix.final_value.round(-1)]).to eq([45.45, 81_820]) # a share of 25/55
    end

    it "measures the mix's fall from its first day, where the benchmark may start falling at once" do
      mix = described_class.new(fall_pct: -10.0, benchmark: series(100_000, 80_000, 90_000)).mix

      expect([mix.share_pct.round(2), mix.final_value.round]).to eq([50, 95_000])
    end

    it "stays in cash beside a strategy that never fell, such as one that never bought" do
      mix = described_class.new(fall_pct: 0.0, benchmark: series(100_000, 50_000, 120_000)).mix

      expect([mix.share_pct, mix.values]).to eq([0, [100_000.0] * 3])
    end

    it "falls within half a point of the strategy over years of ups and downs" do
      random = Random.new(183)
      benchmark = series(*Array.new(900) { |day| 100_000 * Math.exp((day * 0.0004) + (random.rand(-0.1..0.1) * 3)) },
                         from: Date.new(2023, 12, 20))
      fall = -12.34

      expect(described_class.new(fall_pct: fall, benchmark: benchmark).mix.max_drawdown).to be_within(0.5).of(fall)
    end

    it "finds it over two days alone" do
      expect(described_class.new(fall_pct: -20.0, benchmark: series(100_000, 60_000)).mix.share_pct).to be_within(0.001).of(50)
    end

    context "without a mix to compare" do
      it "has none beside a strategy that fell as much as holding or more", :aggregate_failures do
        benchmark = series(100_000, 50_000, 60_000)

        expect(described_class.new(fall_pct: -50.0, benchmark: benchmark).mix).to be_nil
        expect(described_class.new(fall_pct: -60.0, benchmark: benchmark).mix).to be_nil
      end

      it "has none beside a benchmark that never fell" do
        expect(described_class.new(fall_pct: 0.0, benchmark: series(100_000, 110_000, 120_000)).mix).to be_nil
      end

      it "has none without two days of the benchmark" do
        expect(described_class.new(fall_pct: -5.0, benchmark: series(100_000)).mix).to be_nil
      end
    end
  end

  describe "#columns" do
    it "stores the share and what the mix ended with, to the cent" do
      columns = described_class.new(fall_pct: -10.0, benchmark: series(100_000, 70_000, 71_234.567)).columns

      expect(columns).to eq(same_fall_share_pct: 33.3333, same_fall_value: 90_411.53) # 33.3333% of 71,234.567, and 66,666.70 in cash
    end
  end

  describe "the share shown" do
    it "is whole, and never all or nothing", :aggregate_failures do
      shown = [0.3, 40.6, 99.7].map { |share| described_class.mix(series(100_000, 90_000), share_pct: share).shown_share_pct }

      expect(shown).to eq([1, 41, 99])
    end
  end

  describe ".mix" do
    let(:benchmark) { series(100_000, 50_000, 120_000, 90_000, from: Date.new(2025, 12, 30)) }

    it "is the benchmark itself at 100%" do
      expect(described_class.mix(benchmark, share_pct: 100).points).to eq(benchmark.map { |day, value| [day, value.to_f] })
    end

    it "is cash at 0%, which makes nothing" do
      expect(described_class.mix(benchmark, share_pct: 0).return_pct).to eq(0)
    end

    it "falls further the more it holds, yearly returns to its share included" do
      random = Random.new(62)
      benchmark = series(*Array.new(1_500) { 100_000 * (1 + random.rand(-0.6..0.6)) }, from: Date.new(2020, 12, 1))

      falls = (0..100).step(5).map { |share| described_class.mix(benchmark, share_pct: share).max_drawdown }

      expect(falls).to eq(falls.sort.reverse)
    end

    it "measures a return from the series' own first value, as over part of a period" do
      benchmark = [["2024-01-02", 100_000], ["2024-07-01", 50_000], ["2026-01-02", 121_000]]
      scaled = benchmark.map { |day, value| [day, value * 2.5] }

      rates = [benchmark, scaled].map { |points| described_class.mix(points, share_pct: 40) }.map { [it.return_pct, it.annual_return_pct] }
      expect(rates).to eq([[8.4, 4.11]] * 2) # 40% of 121,000 and 60,000 in cash, over two years
    end

    it "measures a year from the dates, whatever the number of days between them", :aggregate_failures do
      sparse = [["2025-01-06", 100_000], ["2025-07-07", 80_000], ["2027-01-06", 121_000]]
      daily = series(*Array.new(731) { |day| 100_000 + (21_000 * day / 730.0) }, from: Date.new(2025, 1, 6))

      rates = [sparse, daily].map { |points| described_class.mix(points, share_pct: 100).annual_return_pct }

      expect(rates).to eq([10.01, 10.01]) # 21% in 730 days
    end
  end

  describe ".verdict" do
    let(:held) { { held_value: 200_000, held_fall_pct: -34.0, days: 3_650 } }

    it "says the strategy did better beside a mix that made less in a year by more than half a point" do
      expect(described_class.verdict(value: 150_000, fall_pct: -12.0, mix_value: 140_000, **held)).to eq(:ahead)
    end

    it "says the mix did better, or that both did about the same", :aggregate_failures do
      expect(described_class.verdict(value: 150_000, fall_pct: -12.0, mix_value: 170_000, **held)).to eq(:behind)
      expect(described_class.verdict(value: 150_000, fall_pct: -12.0, mix_value: 153_000, **held)).to eq(:level)
    end

    context "with nothing to say" do
      it "says nothing beside a strategy that made more than holding, or about as much", :aggregate_failures do
        expect(described_class.verdict(value: 250_000, fall_pct: -12.0, mix_value: 140_000, **held)).to be_nil
        expect(described_class.verdict(value: 199_000, fall_pct: -12.0, mix_value: 140_000, **held)).to be_nil
      end

      it "says nothing beside a strategy that fell as much as holding, as the page rounds the falls" do
        expect(described_class.verdict(value: 150_000, fall_pct: -33.6, mix_value: 190_000, **held)).to be_nil
      end

      it "says nothing beside a strategy that never fell" do
        expect(described_class.verdict(value: 100_000, fall_pct: 0, mix_value: 100_000, **held)).to be_nil
      end

      it "says nothing without a mix" do
        expect(described_class.verdict(value: 150_000, fall_pct: -12.0, mix_value: nil, **held)).to be_nil
      end
    end
  end
end
