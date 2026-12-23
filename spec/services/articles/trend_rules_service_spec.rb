# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::TrendRulesService do
  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:cash) { create(:interest_rate, symbol: "^RATE", name: "Test Rate") }
  let(:dates) { (Date.new(2020, 1, 1)..Date.new(2022, 12, 30)).select(&:on_weekday?) }
  # The first session on which a rule can hold the index.
  let(:start) { dates[described_class::WARMUP] }

  def seed(rate: 0)
    seed_asset_values(index, dates) { |_, i| { close: yield(i) } }
    seed_asset_values(cash, dates) { { close: rate } }
  end

  def call(years: [2022]) = described_class.call(symbol: "^TEST", cash: "^RATE", years: years)
  def rule(fast, slow) = call.splits.first.rows.find { |row| [row.fast, row.slow] == [fast, slow] }

  def yearly(growth, from, to) = ((growth**(365.25 / (to - from))) - 1) * 100

  it "tests 32 rules from the first session with the longest average", :aggregate_failures do
    seed { |i| 100 + i }

    expect(call).to have_attributes(start_date: start, as_of: dates.last)
    expect(call.splits.first.rows.size).to eq(32)
  end

  context "with an index that always rises" do
    before { seed { |i| 100 * (1.001**i) } }

    it "holds it for one fee, just behind the index before the cut and level with it since", :aggregate_failures do
      cut = dates.rindex { |date| date.year < 2022 }
      sessions = cut - described_class::WARMUP
      split = call.splits.first

      expect(split.hold.before).to be_within(0.001).of(yearly(1.001**sessions, start, dates[cut]))
      expect(split.rows.map(&:before)).to all(be_within(0.001).of(yearly(0.999 * (1.001**sessions), start, dates[cut])))
      expect(split.rows.map(&:after)).to all(be_within(0.001).of(split.hold.after))
      expect(split.winners(:before)).to eq(0)
    end
  end

  context "with an index that always falls" do
    before { seed(rate: 3.65) { |i| 1000 * (0.999**i) } }

    it "stays out, earns the short-term rate and beats the index", :aggregate_failures do
      split = call.splits.first
      days = (dates.last - dates[dates.rindex { |date| date.year < 2022 }]).to_i

      expect(split.winners(:before)).to eq(32)
      expect(split.rows.first.after).to be_within(0.05).of(yearly(1.0001**days, 0, days))
      expect(split.rows.map(&:fall)).to all(eq(0))
      expect(split.hold.fall).to be_within(0.001).of(((0.999**(dates.size - 1 - described_class::WARMUP)) - 1) * 100)
    end
  end

  context "with a single jump" do
    let(:jump) { described_class::WARMUP + 20 }

    before { seed { |i| i < jump ? 100 : 120 } }

    # The average catches up 20 sessions later, and the rule sells.
    it "buys at the close after the signal, so it misses the jump and pays a fee each way" do
      cut = dates.rindex { |date| date.year < 2022 }

      expect(rule(1, 20).before).to be_within(0.0001).of(yearly(0.999**2, start, dates[cut]))
    end
  end

  context "with a jump two days after the signal to buy" do
    let(:signal) { described_class::WARMUP + 20 }

    before { seed { |i| i < signal ? 100 : { signal => 101, signal + 1 => 101 }.fetch(i, 150) } }

    it "earns that jump, because it bought at the close before" do
      cut = dates.rindex { |date| date.year < 2022 }

      expect(rule(1, 20).before).to be_within(0.0001).of(yearly((0.999**2) * 150 / 101, start, dates[cut]))
    end
  end

  context "with a fall the day after the signal to sell" do
    let(:drop) { described_class::WARMUP + 20 }

    # Up, one close below the average, then a crash on the next session.
    before { seed { |i| i < drop ? 100 + (i * 0.1) : { drop => 100 }.fetch(i, 50) } }

    it "takes that fall too, because it sells at that close" do
      expect(rule(1, 20).fall).to be < -60
    end
  end

  context "with a rise, then a fall of half" do
    let(:peak) { described_class::WARMUP + 100 }

    before { seed { |i| i <= peak ? 100 + i : (100 + peak) / 2.0 } }

    it "measures the deepest fall from the peak, not from the start" do
      expect(call.splits.first.hold.fall).to be_within(0.001).of(-50)
    end
  end

  context "with a short-term rate that drops to zero after the cut" do
    before do
      seed_asset_values(index, dates) { |_, i| { close: 1000 * (0.999**i) } }
      seed_asset_values(cash, dates) { |date, _| { close: date.year < 2022 ? 3.65 : 0 } }
    end

    it "pays the rate known at each close until the next one" do
      weekend_only = yearly(1.0003, Date.new(2021, 12, 31), dates.last)

      expect(call.splits.first.rows.first.after).to be_within(0.0001).of(weekend_only)
    end
  end

  context "with days when the bond market is closed" do
    before do
      seed_asset_values(index, dates) { |_, i| { close: 1000 * (0.999**i) } }
      seed_asset_values(cash, dates.reject(&:monday?)) { { close: 3.65 } }
    end

    it "keeps paying the last rate known" do
      days = (dates.last - Date.new(2021, 12, 31)).to_i

      expect(call.splits.first.rows.first.after).to be_within(0.05).of(yearly(1.0001**days, 0, days))
    end
  end

  it "keeps only the years with sessions on both sides" do
    seed { |i| 100 + i }

    expect(call(years: [2015, 2021, 2022, 2023, 2030]).splits.map(&:year)).to eq([2022])
  end

  it "ranks the rules by what they earned before the cut, and leaves ties out of the winners", :aggregate_failures do
    rows = [[4, 9], [6, 1], [5, 8], [7, 5]].map do |before, after|
      described_class::Row.new(fast: 1, slow: 20, before: before, after: after, fall: -1)
    end
    split = described_class::Split.new(year: 2022, hold: rows.third, rows: rows)

    expect(split.best_before(2).map(&:before)).to eq([7, 6])
    expect([split.winners(:before), split.winners(:after)]).to eq([2, 1])
  end

  it "gives nothing without enough history" do
    seed_asset_values(index, dates.first(301)) { { close: 100 } }
    seed_asset_values(cash, dates.first(301)) { { close: 1 } }

    expect(call).to be_nil
  end

  it "gives nothing without the short-term rate" do
    seed_asset_values(index, dates) { { close: 100 } }

    expect(call).to be_nil
  end
end
