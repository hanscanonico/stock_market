# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RandomDatesService do
  let(:first_day) { Date.new(2025, 3, 3) }

  # Bought on day 0, 10, 20... and sold three days later.
  let(:holdings) { [[0, 3], [10, 13], [20, 23], [30, 33], [40, 43]] }

  # +moves+ is what the asset's price is multiplied by on some days.
  def test_of(holdings, moves: {}, days: 60, **attributes)
    price = 100_000.0
    prices = Array.new(days) { |day| [(first_day + day).iso8601, (price *= moves.fetch(day, 1)).round(2)] }
    sides = holdings.flat_map { |bought, sold| [[bought, "buy"], ([sold, "sell"] if sold)].compact }
    create(:arena_backtest, :example, example_symbol: "GLD", starts_on: first_day, ends_on: first_day + 60, benchmark: prices,
                                      sides: sides.to_h.transform_keys { |day| (first_day + day).iso8601 },
                                      closed_trades_count: holdings.count(&:last), winning_trades_count: 0, **attributes)
  end

  def compare(...) = described_class.call(test_of(...))

  it "finds that hardly any random dates catch every rise" do
    rises = holdings.to_h { |bought, _| [bought + 2, 1.1] }

    expect(compare(holdings, moves: rises)).to have_attributes(random_beaten_pct: be > 99, verdict: :rare)
  end

  it "finds that nearly all avoid some of the falls the strategy went through" do
    falls = holdings.to_h { |bought, _| [bought + 2, 0.9] }

    expect(compare(holdings, moves: falls)).to have_attributes(random_beaten_pct: be < 1, verdict: :poor)
  end

  it "scales the final value by the gains, so the costs stay in it" do
    result = compare(holdings, moves: { 50 => 2 }, final_value: 115_000)

    expect(result).to have_attributes(random_median_value: 115_000, random_high_value: 230_000)
  end

  # The price doubles once. Five holdings of three days cover that day in about one draw in four.
  context "with a single rise" do
    it "finds how often random dates catch what the strategy missed" do
      expect(compare(holdings, moves: { 50 => 2 }, final_value: 100_000))
        .to have_attributes(random_beaten_pct: 0, random_median_value: 100_000, random_high_value: 200_000)
    end

    it "finds how often they miss what it caught" do
      expect(compare(holdings, moves: { 12 => 2 }, final_value: 200_000))
        .to have_attributes(random_beaten_pct: be_between(67, 80), random_low_value: 100_000, random_median_value: 100_000,
                            random_high_value: 200_000)
    end
  end

  # Held 40 days of 59, then a day at a time: in that order, every date catches the rise of day 15.
  it "puts the trades in another order too" do
    long_first = [[0, 40], [42, 43], [45, 46], [48, 49], [51, 52]]

    expect(compare(long_first, moves: { 15 => 2 })).to have_attributes(random_beaten_pct: be > 1)
  end

  # Held 50 days of 59: every draw catches the rise once, and half of them catch the fall that the run missed.
  # Trades that overlap catch the fall twice, or miss the rise.
  it "never holds the asset twice at once" do
    long = Array.new(5) { |n| [n * 12, (n * 12) + 10] }

    expect(compare(long, moves: { 11 => 0.9, 30 => 2 }, final_value: 200_000))
      .to have_attributes(random_low_value: 180_000, random_high_value: 200_000)
  end

  it "counts a position still open until the last day" do
    held_to_the_end = [*holdings, [50, nil]]

    expect(compare(held_to_the_end, moves: { 59 => 2 }).random_beaten_pct).to be > 50
  end

  it "draws the same dates each time" do
    test = test_of(holdings, moves: { 12 => 2, 41 => 0.7 })

    expect(described_class.call(test)).to eq(described_class.call(Arena::Backtest.find(test.id)))
  end

  context "without a comparison to make" do
    it "leaves out a test with a handful of trades" do
      expect(compare(holdings.first(4))).to be_nil
    end

    it "leaves out a test on a list, whose rules also choose what to buy" do
      expect(compare(holdings, example_symbol: nil)).to be_nil
    end

    it "leaves out a test in rounds" do
      expect(described_class.call(create(:arena_backtest, :succeeded, :often_right))).to be_nil
    end

    it "leaves out an asset without a price on the first day" do
      expect(described_class.call(test_of(holdings).tap { |test| test.benchmark = [] })).to be_nil
    end

    it "leaves out an asset on which every date makes the same" do
      expect(compare(holdings, moves: (1..59).index_with(1.01))).to be_nil
    end

    it "leaves out trades that fill the whole period" do
      back_to_back = Array.new(5) { |n| [n * 4, (n * 4) + 3] }

      expect(compare(back_to_back, days: 20)).to be_nil
    end
  end
end
