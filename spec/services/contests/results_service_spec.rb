# frozen_string_literal: true

require "rails_helper"

RSpec.describe Contests::ResultsService do
  let(:week) { (Date.new(2027, 1, 4)..Date.new(2027, 1, 8)).to_a }
  let(:spy) { create(:etf, symbol: "SPY") }

  def priced(symbol, closes)
    asset = create(:stock, symbol: symbol)
    seed_asset_values(asset, closes.keys) { |day, _| { open: closes[day], close: closes[day] } }
    asset
  end

  def closes(values, days = week) = days.first(values.size).zip(values).to_h

  def results(lines, last_day: week.last)
    described_class.call(starts_on: week.first, last_day: last_day, index_id: spy.id, lines: lines)
  end

  before { seed_asset_values(spy, week) { |_day, i| { close: [400, 404, 408, 402, 412][i] } } }

  # Worked out by hand: (+20% - 10% + 10% + 5% + 10%) / 5 = +7%.
  describe "a player's five, bought in equal parts at the first day's close and held" do
    let(:rising) { priced("RISE", closes([10, 10.5, 11, 11.5, 12])) }
    let(:falling) { priced("FALL", closes([50, 49, 48, 47, 45])) }
    let(:bought) { priced("TAKE", closes([30, 31])) }
    let(:stopped) { priced("STOP", closes([20, 21])) }
    let(:halted) { priced("HALT", closes([80, 84, 88, 80, 88], [Date.new(2026, 12, 31), *week.drop(1)])) }
    let(:player) { [rising, falling, bought, stopped, halted].map(&:id) }

    before do
      stub_const("AssetTakeover::REGISTRY",
                 { "TAKE" => AssetTakeover.new(symbol: "TAKE", closed_on: week[2], cash_per_share: 33) })
    end

    it "comes to +7% at the last close" do
      line = results({ "player" => player }).line("player")
      expect(line.change).to be_within(1e-9).of(7)
    end

    it "counts each day from the closes up to it" do
      points = results({ "player" => player }).line("player").points
      expect(points.first).to be_within(1e-9).of(0)
      expect(points.second).to be_within(1e-9).of((5 - 2 + (10.0 / 3) + 5 + 5) / 5)
      expect(points.size).to eq(5)
    end

    it "pays a company bought for cash the deal's price from its closing day" do
      holding = results({ "player" => player }).line("player").holdings.find { it.asset_id == bought.id }
      expect(holding).to have_attributes(change: be_within(1e-9).of(10), paid: true, counted_on: nil)
    end

    it "counts a share that stopped trading at its last close, and says which" do
      holding = results({ "player" => player }).line("player").holdings.find { it.asset_id == stopped.id }
      expect(holding).to have_attributes(change: be_within(1e-9).of(5), counted_on: week[1], paid: false)
    end

    it "starts a share halted on the first day from its close before it" do
      holding = results({ "player" => player }).line("player").holdings.find { it.asset_id == halted.id }
      expect(holding.change).to be_within(1e-9).of(10)
    end
  end

  it "ranks the S&P 500 through SPY, dividends in its closes" do
    expect(results({ "sp500" => [spy.id] }).line("sp500").change).to be_within(1e-9).of(3)
  end

  it "follows the stored closes once they are restated after a split" do
    split = priced("SPLT", closes([200, 200, 100, 100, 110]))
    expect(results({ "player" => [split.id] }).line("player").change).to be_within(1e-9).of(-45)

    Assets::Value.where(asset: split, date: week.first(2)).update_all(close: 100)
    expect(results({ "player" => [split.id] }).line("player").change).to be_within(1e-9).of(10)
  end

  it "stops at the contest's last day" do
    rising = priced("RISE", closes([10, 10.5, 11, 11.5, 12]))
    found = results({ "player" => [rising.id] }, last_day: week[2])
    expect(found.as_of).to eq(week[2])
    expect(found.line("player").change).to be_within(1e-9).of(10)
  end

  it "marks no share still trading at the last close as stopped" do
    rising = priced("RISE", closes([10, 10.5, 11, 11.5, 12]))
    expect(results({ "player" => [rising.id] }).line("player").holdings.sole.counted_on).to be_nil
  end

  it "starts from a close up to a week before the first day, and no older one" do
    week_old = priced("WEEK", { Date.new(2026, 12, 28) => 10, week.last => 11 })
    older = priced("OLDR", { Date.new(2026, 12, 27) => 10, week.last => 11 })
    found = results({ "week_old" => [week_old.id], "older" => [older.id] })
    expect(found.line("week_old").change).to be_within(1e-9).of(10)
    expect(found.line("older").change).to be_nil
  end

  it "has no result without the index" do
    found = described_class.call(starts_on: week.first, last_day: week.last, index_id: nil, lines: { "sp500" => [spy.id] })
    expect(found.as_of).to be_nil
  end

  it "waits for a share without a close to start from" do
    later = priced("LATE", closes([10, 11], week.last(2)))
    line = results({ "player" => [later.id] }).line("player")
    expect(line.change).to be_nil
    expect(line.points).to eq([])
  end

  it "has no result before the first day's close of the index" do
    found = described_class.call(starts_on: Date.new(2027, 1, 11), last_day: Date.new(2027, 2, 10), index_id: spy.id,
                                 lines: { "sp500" => [spy.id] })
    expect(found.as_of).to be_nil
  end
end
