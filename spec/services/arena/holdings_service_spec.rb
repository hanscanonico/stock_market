# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::HoldingsService do
  let(:monday) { Date.new(2026, 11, 30) }
  let(:friday) { monday - 3 }
  let(:round) { create(:arena_round, agent: agent, started_on: monday, ends_on: monday.end_of_month, cash_balance: 0) }
  let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", config: { "top_n" => 1 }) }
  let(:stock) { create(:stock, symbol: "NVDA") }

  def store(asset, closes)
    closes.each { |date, close| create(:stock_value, asset: asset, date: date, base_price: close) }
  end

  def hold(asset, price:, priced_on: monday)
    create(:arena_position, round: round, asset: asset, shares: 10, entry_price: price, entry_usd_price: price,
                            entry_date: monday, entry_priced_on: priced_on)
  end

  def holding = described_class.call(round: round).sole

  it "leaves a holding alone while the close it was bought at stands" do
    store(stock, monday => 400, monday + 1 => 404)
    hold(stock, price: 400)

    expect(holding).to have_attributes(shares: 10, entry_price: 400, entry_usd_price: 400)
    expect(holding).not_to be_changed
  end

  context "with a purchase filled at Friday's close, Monday's being stored after the run" do
    before do
      store(stock, ((friday - 9)..friday).index_with(100))
      round.update!(cash_balance: 100_000)
      Arena::RebalanceService.call(round: round, on: monday)
      store(stock, monday => 103)
    end

    it "follows Friday's close, not the day of the purchase", :aggregate_failures do
      expect(round.positions.sole).to have_attributes(entry_date: monday, entry_priced_on: friday, entry_price: 100)
      expect(holding).not_to be_changed

      stock.asset_values.update_all("close = close / 2")
      expect(holding.entry_price).to eq(50)
    end
  end

  context "with a second purchase, then a four-for-one split" do
    let(:bought) { hold(stock, price: 400) }

    before do
      bought.add(30, price: 440.to_d, usd_price: 440.to_d, priced_on: monday + 2)
      bought.save!
      store(stock, ((monday - 10)..(monday + 1)).index_with { |_date| 100 }.merge(monday + 2 => 110, monday + 3 => 111))
    end

    it "counts all its shares from the last purchase, at a quarter of the average price", :aggregate_failures do
      expect(bought.reload).to have_attributes(shares: 40, entry_price: 430, entry_usd_price: 430, restated_from: 440)
      2.times do
        expect(holding).to have_attributes(shares: 160, entry_price: 107.5, entry_usd_price: 107.5, restated_from: 110)
      end
    end

    it "counts its highest close from that of the last purchase, not from the average" do
      expect(Arena::Peak.at_purchase(holding)).to have_attributes(close: 110, on: monday + 2)
    end

    it "sells a part of the shares as they are counted now, and keeps the count", :aggregate_failures do
      Arena::RoundLedger.new(round).sell(holding, shares: 60, price: 111, proceeds: 6_660, fee: 0, on: monday + 3)

      expect(bought.reload).to have_attributes(status: "open", shares: 100, entry_price: 107.5, restated_from: 110)
      expect(holding).not_to be_changed
      expect(round.trades.sole).to have_attributes(side: "sell", shares: 60, cash_delta: 6_660)
    end
  end

  context "with a four-for-one split since, which divides the stored closes before it" do
    let(:bought) { hold(stock, price: 400) }

    before do
      store(stock, ((monday - 10)..monday).index_with { |_date| 100 }.merge(monday + 1 => 101))
      bought
    end

    it "holds four times the shares at a quarter of the price, and saves nothing", :aggregate_failures do
      2.times { expect(holding).to have_attributes(shares: 40, entry_price: 100, entry_usd_price: 100) }
      expect(bought.reload).to have_attributes(shares: 10, entry_price: 400)
    end

    it "is valued and settled at what the new shares are worth" do
      expect(Arena::ValuationService.call(round: round, on: monday + 1)).to eq(4_040)

      Arena::RoundSettlementService.call(round: round, settle_on: monday + 1)
      expect(round.reload.final_value).to eq(4_040)
    end

    it "is sold with every share it now holds" do
      faster = create(:stock, symbol: "FAST")
      store(faster, ((monday - 10)..(monday + 1)).each_with_index.to_h { |date, i| [date, 100 + (i * 10)] })

      Arena::RebalanceService.call(round: round, on: monday + 1)

      expect(round.trades.side_sell.sole).to have_attributes(asset: stock, shares: 40, price: 101)
      expect(bought.reload).to have_attributes(status: "closed", shares: 40, entry_price: 100)
    end

    it "is shown to Claude at the new entry price" do
      claude = create(:arena_agent, strategy_key: "claude_haiku", horizon: "year")
      round.update!(agent: claude, horizon: "year", ends_on: Date.new(2026, 12, 31))

      brief = Arena::DecisionBriefService.call(agent: claude, as_of: monday + 1)

      expect(brief.payload["candidates"].sole["holding"]).to include("entry_price" => 100.0, "unrealized_return" => 0.01)
    end
  end

  it "counts a dividend, which the stored closes before it are lowered by" do
    store(stock, monday => 98, monday + 1 => 98)
    hold(stock, price: 100)

    expect(Arena::ValuationService.call(round: round, on: monday + 1)).to be_within(0.01).of(1_000)
  end

  it "doesn't follow a close far from all those around it, such as pence for pounds" do
    store(stock, friday => 4000, monday => 40, monday + 1 => 4100)
    hold(stock, price: 4000)
    expect(holding).not_to be_changed

    stock.asset_values.find_by!(date: monday).update_columns(close: 400_000)
    expect(holding).not_to be_changed

    stock.asset_values.where(date: ..monday).update_all(close: 0)
    expect(holding).not_to be_changed
  end

  it "follows a history rescaled on both sides of the purchase, or on the only side stored" do
    store(stock, monday => 100, monday + 1 => 130, monday + 2 => 124)
    hold(stock, price: 400)
    expect(holding.entry_price).to eq(100)

    stock.asset_values.where(date: (monday + 1)..).delete_all
    store(stock, friday => 85)
    expect(holding.entry_price).to eq(100)
  end

  it "keeps the purchase as it was without that day's close, or without knowing the day" do
    store(stock, friday => 100, monday + 1 => 100)
    hold(stock, price: 120).then { |position| expect(holding).to eq(position).and have_attributes(entry_price: 120) }

    round.positions.sole.update!(entry_priced_on: nil, entry_date: friday)
    expect(holding.entry_price).to eq(120)
  end

  it "leaves a coin alone, whose close still moves after a purchase made during its day" do
    coin = create(:crypto, symbol: "BTC-USD")
    store(coin, monday => 47_000)
    hold(coin, price: 46_000)

    expect(holding.entry_price).to eq(46_000)
  end

  it "lists the holdings in the order they were bought" do
    assets = %w[ZM AMD NVDA].map { |symbol| create(:stock, symbol: symbol) }
    positions = assets.map { |asset| hold(asset, price: 100) }
    positions.first.touch

    expect(described_class.call(round: round)).to eq(positions)
  end
end
