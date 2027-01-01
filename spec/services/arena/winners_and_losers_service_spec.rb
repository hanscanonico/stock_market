# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::WinnersAndLosersService do
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:tuesday) { WinnersAndLosersRounds::MONDAY + 1 }

  def sales = described_class.call
  def row(group) = [*sales.versions, *sales.rules].find { |found| found.group == group }

  it "counts, on a day with a sale, the winning and the losing positions sold and kept" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90, "DOWN" => 95 }, sold: %w[LOSS])

    expect(row("claude-opus-5-5")).to have_attributes(winners: 1, winners_sold: 0, losers: 2, losers_sold: 1)
  end

  it "counts a position at the price paid as a loss, once the costs of buying and selling it are in" do
    sale_day(opus, { "FLAT" => 100.08, "LOSS" => 90 }, sold: %w[LOSS])

    expect(row("claude-opus-5-5")).to have_attributes(winners: 0, losers: 2)
  end

  it "counts a gain past those costs as a gain" do
    sale_day(opus, { "GAIN" => 100.2, "LOSS" => 90 }, sold: %w[LOSS])

    expect(row("claude-opus-5-5")).to have_attributes(winners: 1, losers: 1)
  end

  it "measures a gain in dollars against the price paid, the costs of buying and selling included" do
    allow(Arena::WinnersAndLosers).to receive(:from).and_call_original
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    sales

    expect(Arena::WinnersAndLosers).to have_received(:from)
      .with(contain_exactly(have_attributes(gain: be_within(0.005).of(9.89)), have_attributes(gain: be_within(0.005).of(-10.145))),
            rules: described_class::RULES)
  end

  it "leaves out a position with no close since the day it was bought, whether or not the purchase recorded it" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    quiet = create(:stock, symbol: "QUIET")
    closes_of(quiet, WinnersAndLosersRounds::MONDAY => 100)
    [[quiet, nil], [create(:stock, symbol: "NEVER"), WinnersAndLosersRounds::MONDAY]].each do |asset, priced_on|
      create(:arena_position, round: Arena::Round.sole, asset: asset, entry_price: 100, entry_usd_price: 100,
                              entry_date: WinnersAndLosersRounds::MONDAY, entry_priced_on: priced_on)
    end

    expect(row("claude-opus-5-5").positions).to eq(2)
  end

  it "leaves out a position with no close since its purchase" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    quiet = create(:stock, symbol: "QUIET")
    closes_of(quiet, WinnersAndLosersRounds::MONDAY => 100)
    create(:arena_position, round: Arena::Round.sole, asset: quiet, entry_price: 100, entry_usd_price: 100,
                            entry_date: WinnersAndLosersRounds::MONDAY, entry_priced_on: WinnersAndLosersRounds::MONDAY)

    expect(row("claude-opus-5-5").positions).to eq(2)
  end

  it "bears a sale without costs, a takeover's payout, as no choice", :aggregate_failures do
    sale_day(opus, { "GAIN" => 110, "PAID" => 90, "DOWN" => 95 }, sold: %w[PAID], fee: 0)

    expect(sales.versions).to be_empty
    expect(sales.bands.sum(&:positions)).to eq(0)
  end

  it "leaves out a cash payout on a day with a chosen sale" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90, "PAID" => 80 }, sold: %w[LOSS PAID])
    Arena::Trade.joins(:asset).find_by!(assets: { symbol: "PAID" }).update!(fee: 0)

    expect(row("claude-opus-5-5")).to have_attributes(winners: 1, losers: 1, losers_sold: 1)
  end

  it "counts no day for a round that held a single position as it began" do
    sale_day(opus, { "LOSS" => 90 }, sold: %w[LOSS])
    create(:arena_position, round: Arena::Round.sole, asset: create(:stock, symbol: "NEW"), entry_price: 100,
                            entry_usd_price: 100, entry_date: tuesday, entry_priced_on: tuesday)

    expect(sales.versions).to be_empty
  end

  it "counts no day for a round that held a single position" do
    sale_day(opus, { "LOSS" => 90 }, sold: %w[LOSS])

    expect(sales.versions).to be_empty
  end

  it "counts each day for the model version that decided it" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS], model: "claude-opus-5-6")

    expect(sales.versions.map(&:group)).to eq(%w[claude-opus-5-6])
  end

  it "counts the same choice made in two rounds once" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    sale_day(create(:arena_agent, strategy_key: "claude_opus", horizon: "two_weeks"), { "GAIN" => 110, "LOSS" => 90 },
             sold: %w[LOSS])

    expect(row("claude-opus-5-5")).to have_attributes(winners: 1, losers: 1, losers_sold: 1)
  end

  it "counts a position kept as a gain or a loss only if the day's low and high are on the same side of the price paid" do
    sale_day(opus, { "SPAN" => [95, 110, 112], "ABOVE" => [101, 110, 112], "BELOW" => [85, 90, 98], "LOSS" => 90 },
             sold: %w[LOSS])

    expect(row("claude-opus-5-5")).to have_attributes(winners: 1, winners_sold: 0, losers: 2, losers_sold: 1)
  end

  it "places a position kept with a range across the price paid in the table by size, by its close" do
    sale_day(opus, { "SPAN" => [95, 103, 112], "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    stub_const("Arena::WinnersAndLosers::ENOUGH_POSITIONS", 2)

    expect([row("claude-opus-5-5").positions, sales.bands.map { |band| [band.from, band.positions, band.sold] }])
      .to eq([2, [[-Float::INFINITY, 1, 1], [2, 1, 0], [5, 1, 0]]])
  end

  context "with a dividend paid after the day counted" do
    # The source lowers every close before a dividend by its share of the close before it: 5 of 105 here.
    def lowered(close) = (close * 100 / 105.0).round(4)

    before do
      sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
      paid = create(:stock, symbol: "PAID")
      closes_of(paid, WinnersAndLosersRounds::MONDAY => lowered(100), tuesday => lowered(105))
      Assets::Value.create!(asset: paid, date: tuesday + 1, open: 100, high: 100, low: 100, close: 100, volume: 1000,
                            dividends: 5, stock_splits: 0)
    end

    [nil, WinnersAndLosersRounds::MONDAY].each do |priced_on|
      it "sets the day's quote against the price paid, the dividend put back (close recorded: #{priced_on.present?})" do
        create(:arena_position, round: Arena::Round.sole, asset: Asset.find_by!(symbol: "PAID"), entry_price: 100,
                                entry_usd_price: 100, entry_date: WinnersAndLosersRounds::MONDAY, entry_priced_on: priced_on)

        expect(row("claude-opus-5-5")).to have_attributes(winners: 2, losers: 1)
      end
    end
  end

  context "with a dividend paid between the purchase and the day counted" do
    before do
      sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
      paid = create(:stock, symbol: "PAID")
      closes_of(paid, WinnersAndLosersRounds::MONDAY => 95)
      Assets::Value.create!(asset: paid, date: tuesday, open: 99, high: 99, low: 99, close: 99, volume: 1000,
                            dividends: 5, stock_splits: 0)
    end

    [nil, WinnersAndLosersRounds::MONDAY].each do |priced_on|
      it "leaves the dividend out, as Odean did (close recorded: #{priced_on.present?})" do
        create(:arena_position, round: Arena::Round.sole, asset: Asset.find_by!(symbol: "PAID"), entry_price: 100,
                                entry_usd_price: 100, entry_date: WinnersAndLosersRounds::MONDAY, entry_priced_on: priced_on)

        expect(row("claude-opus-5-5")).to have_attributes(winners: 1, losers: 2)
      end
    end
  end

  it "sets a purchase made before a split against the day's close at the split's scale" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    split = create(:stock, symbol: "SPLIT")
    closes_of(split, WinnersAndLosersRounds::MONDAY => 50, tuesday => 52.5)
    Assets::Value.create!(asset: split, date: tuesday + 1, open: 52, high: 52, low: 52, close: 52, volume: 1000,
                          dividends: 0, stock_splits: 2)
    create(:arena_position, round: Arena::Round.sole, asset: split, entry_price: 100, entry_usd_price: 100,
                            entry_date: WinnersAndLosersRounds::MONDAY)

    expect(row("claude-opus-5-5")).to have_attributes(winners: 2, losers: 1)
  end

  it "sets a purchase made before purchases recorded their close against the close it was bought at" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    late = create(:stock, symbol: "LATE")
    closes_of(late, (WinnersAndLosersRounds::MONDAY - 1) => 100, WinnersAndLosersRounds::MONDAY => 110)
    create(:arena_position, round: Arena::Round.sole, asset: late, entry_price: 100, entry_usd_price: 100,
                            entry_date: WinnersAndLosersRounds::MONDAY)

    expect(row("claude-opus-5-5")).to have_attributes(winners: 2, losers: 1)
  end

  context "when its day has no range that holds the close" do
    it "judges a kept position by its close" do
      sale_day(opus, { "BROKEN" => [0, 110, 0], "LOSS" => 90 }, sold: %w[LOSS])

      expect(row("claude-opus-5-5")).to have_attributes(winners: 1, losers: 1)
    end
  end

  it "judges a sale by what it brought in, whatever the stored closes say now" do
    sale_day(opus, { "GAIN" => 110, "SOLD" => 90 }, sold: %w[SOLD])
    Arena::Trade.sole.update!(cash_delta: 1010)

    expect(row("claude-opus-5-5")).to have_attributes(winners: 2, winners_sold: 1, losers: 0)
  end

  it "sets a sale against the price the ledger held, not one restated to closes that moved since" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    Assets::Value.where(date: WinnersAndLosersRounds::MONDAY).update_all(close: 80, low: 80, high: 80)

    expect(row("claude-opus-5-5")).to have_attributes(winners: 1, losers: 1, losers_sold: 1)
  end

  it "counts a sale with no close since the purchase, by its price" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    Assets::Value.find_by!(asset: Asset.find_by!(symbol: "LOSS"), date: tuesday).destroy!

    expect(row("claude-opus-5-5")).to have_attributes(winners: 1, losers: 1, losers_sold: 1)
  end

  it "reads the closes of a position bought weeks before the others" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    old = create(:stock, symbol: "OLD")
    closes_of(old, (WinnersAndLosersRounds::MONDAY - 21) => 100, (WinnersAndLosersRounds::MONDAY - 20) => 110)
    create(:arena_position, round: Arena::Round.sole, asset: old, entry_price: 100, entry_usd_price: 100,
                            entry_date: WinnersAndLosersRounds::MONDAY - 21)

    expect(row("claude-opus-5-5")).to have_attributes(winners: 2, losers: 1)
  end

  it "counts a rule in the rounds that a Claude agent played too", :aggregate_failures do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    breakout = create(:arena_agent, strategy_key: "bollinger_breakout")
    sale_day(breakout, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[GAIN])
    sale_day(breakout, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[GAIN], started_on: WinnersAndLosersRounds::MONDAY - 7)

    expect(row("bollinger_breakout")).to have_attributes(winners: 1, winners_sold: 1, losers: 1, losers_sold: 0)
    expect(sales.versions.map(&:group)).to eq(%w[claude-opus-5-5])
  end

  it "never counts a member's agent" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    sale_day(create(:arena_agent, :owned, strategy_key: "bollinger_breakout"), { "GAIN" => 110, "LOSS" => 90 },
             sold: %w[GAIN])

    expect(sales.rules).to be_empty
  end

  it "counts the positions of every decision, with a sale or not, by gain or loss" do
    sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
    create(:arena_decision, agent: opus, as_of: tuesday + 1)
    closes_of(Asset.find_by(symbol: "GAIN"), tuesday + 1 => 112)
    stub_const("Arena::WinnersAndLosers::ENOUGH_POSITIONS", 2)

    expect(sales.bands.map { |band| [band.from, band.positions, band.sold] })
      .to eq([[-Float::INFINITY, 1, 1], [5, 1, 0], [10, 1, 0]])
  end

  context "with a cache" do
    before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

    it "shows what the last run worked out until the next one works it out again", :aggregate_failures do
      sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
      described_class.refresh
      sale_day(create(:arena_agent, strategy_key: "claude_opus", horizon: "two_weeks"), { "UP" => 110, "DOWN" => 90 },
               sold: %w[DOWN])

      expect(row("claude-opus-5-5").positions).to eq(2)
      expect(described_class.refresh.versions.sole.positions).to eq(4)
      expect(row("claude-opus-5-5").positions).to eq(4)
    end
  end

  context "with four weeks of closes after the day with a sale" do
    before do
      spy = create(:etf, symbol: "SPY")
      closes_of(spy, tuesday => 100, tuesday + 28 => 102)
      sale_day(opus, { "GAIN" => 110, "LOSS" => 90 }, sold: %w[LOSS])
      closes_of(Asset.find_by(symbol: "GAIN"), tuesday + 27 => 121)
      closes_of(Asset.find_by(symbol: "LOSS"), tuesday + 28 => 90)
      stub_const("Arena::WinnersAndLosers::ENOUGH_POSITIONS", 2)
    end

    it "sets the winners kept against the losers sold, beside the S&P 500" do
      expect(sales.paid).to have_attributes(kind: :early, kept: 1, sold: 1, days: 1, mean: be_within(1e-9).of(12))
    end

    it "leaves out the winners sold and the losers kept" do
      closes_of(Asset.find_by(symbol: "SPY"), tuesday - 7 => 100, tuesday + 21 => 102)
      sale_day(create(:arena_agent, strategy_key: "claude_opus", horizon: "two_weeks"), { "GAIN" => 110, "LOSS" => 90 },
               sold: %w[GAIN])

      expect(sales.paid).to have_attributes(kept: 1, sold: 1)
    end

    it "takes a last close three weeks on, not earlier" do
      Assets::Value.find_by!(asset: Asset.find_by(symbol: "LOSS"), date: tuesday + 28).update!(date: tuesday + 21)
      closes_of(Asset.find_by(symbol: "LOSS"), tuesday + 20 => 90)
      expect(sales.paid).to have_attributes(sold: 1)

      Assets::Value.find_by!(asset: Asset.find_by(symbol: "LOSS"), date: tuesday + 21).destroy!
      expect(described_class.call.paid).to be_nil
    end

    it "waits until the S&P 500 has closed four weeks after the day" do
      Assets::Value.find_by!(asset: Asset.find_by(symbol: "SPY"), date: tuesday + 28).update!(date: tuesday + 27)
      Assets::Value.find_by!(asset: Asset.find_by(symbol: "LOSS"), date: tuesday + 28).update!(date: tuesday + 22)

      expect(sales.paid).to be_nil
    end

    it "counts a cash takeover within the four weeks at the deal's price" do
      Assets::Value.find_by!(asset: Asset.find_by(symbol: "LOSS"), date: tuesday + 28).destroy!
      gaps = [tuesday, tuesday + 1, tuesday + 28, tuesday + 29].map do |closed_on|
        stub_const("AssetTakeover::REGISTRY", { "LOSS" => AssetTakeover.new(symbol: "LOSS", closed_on:, cash_per_share: 81) })
        described_class.call.paid&.mean
      end

      expect(gaps).to match([nil, be_within(1e-9).of(22), be_within(1e-9).of(22), nil])
    end
  end
end
