# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RebalanceService do
  def with_final_close(asset, final_close)
    closes = [100, 100, 100, 100, 100, final_close]
    closes.each_with_index do |close, i|
      create(:stock_value, asset: asset, date: Date.current - (closes.size - 1 - i).days, base_price: close)
    end
    asset
  end

  def stock_with_final_close(symbol, final_close, currency: "USD")
    with_final_close(create(:stock, symbol: symbol, currency: currency), final_close)
  end

  let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 5 }) }
  let(:round) { create(:arena_round, agent: agent, cash_balance: 100_000, starting_cash: 100_000) }

  before do
    [120, 118, 116, 114, 112, 110].each_with_index { |close, i| stock_with_final_close("S#{i}", close) }
  end

  it "buys the top-N equal-weighted picks, draining cash and charging fees" do
    described_class.call(round: round, on: Date.current)
    round.reload

    expect(round.positions.status_open.count).to eq(5)
    expect(round.trades_count).to eq(5)
    expect(round.fees_paid).to be_positive
    expect(round.cash_balance).to be_within(1).of(0)
  end

  it "trades nothing for a paused agent" do
    agent.pause
    expect { described_class.call(round: round, on: Date.current) }.not_to change(Arena::Trade, :count)
  end

  it "logs one buy trade per opened position with a negative cash impact" do
    described_class.call(round: round, on: Date.current)
    round.reload

    expect(round.trades.count).to eq(round.trades_count)
    buys = round.trades.side_buy
    expect(buys.count).to eq(5)
    expect(buys.map(&:executed_on).uniq).to eq([Date.current])
    expect(buys).to all(have_attributes(cash_delta: a_value < 0, fee: a_value > 0))
  end

  context "when a holding is closed" do
    it "logs a sell trade with positive proceeds" do
      described_class.call(round: round, on: Date.current)
      newcomer = stock_with_final_close("S6", 300) # strongest momentum → displaces a holding
      described_class.call(round: round, on: Date.current)

      sell = round.trades.side_sell.last
      expect(sell).to be_present
      expect(sell.cash_delta).to be_positive
      expect(round.trades.side_buy.where(asset: newcomer)).to exist
    end
  end

  it "excludes the weakest performer from the basket" do
    described_class.call(round: round, on: Date.current)
    weakest = Asset.find_by(symbol: "S5") # final close 110 — lowest momentum

    expect(round.positions.status_open.map(&:asset_id)).not_to include(weakest.id)
  end

  context "with a repeated run on the same data" do
    it "makes no further trades" do
      described_class.call(round: round, on: Date.current)

      expect { described_class.call(round: round, on: Date.current) }
        .not_to(change { round.reload.trades_count })
    end
  end

  context "with a failure booking a trade mid-rebalance" do
    it "rolls back the position close so no partial state is committed" do
      described_class.call(round: round, on: Date.current) # opens the initial 5-name book
      round.reload
      stock_with_final_close("S6", 300) # strongest momentum → forces a sell + a buy

      open_before = round.positions.status_open.order(:id).pluck(:id)
      cash_before = round.cash_balance
      trades_before = round.trades.count

      allow(round).to receive(:record_trade!).and_raise(StandardError, "boom")

      expect { described_class.call(round: round, on: Date.current) }.to raise_error(StandardError, "boom")

      round.reload
      expect(round.positions.status_open.order(:id).pluck(:id)).to eq(open_before)
      expect(round.positions.where(status: "closed")).to be_empty
      expect(round.cash_balance).to eq(cash_before)
      expect(round.trades.count).to eq(trades_before)
    end
  end

  it "snapshots the book it bought at the day's closes plus the cash left" do
    described_class.call(round: round, on: Date.current)
    round.reload

    invested = round.positions.status_open.sum { |position| position.shares * position.entry_usd_price }
    expect(round.snapshots.sole).to have_attributes(date: Date.current)
    expect(round.snapshots.sole.total_value).to be_within(0.01).of(invested + round.cash_balance)
  end

  context "with a held stock that stopped quoting while other stocks still quote" do
    let(:gone) { create(:stock, symbol: "GONE") }
    let!(:held) { create(:arena_position, round: round, asset: gone, shares: 10, entry_price: 40) }

    before do
      create(:stock_value, asset: gone, date: Date.current - 20, base_price: 50)
      allow(Sentry).to receive(:initialized?).and_return(true)
      allow(Sentry).to receive(:capture_message)
    end

    it "sells it at its last close, fee-free, and reports the exit once instead of a skipped trade" do
      described_class.call(round: round, on: Date.current)

      expect(held.reload).to have_attributes(status: "closed", exit_price: 50, exit_date: Date.current)
      expect(round.trades.side_sell.find_by(asset: gone)).to have_attributes(price: 50, cash_delta: 500, fee: 0)
      expect(Sentry).to have_received(:capture_message).with(
        "Arena position exited at a stale close",
        hash_including(extra: hash_including(symbol: "GONE", priced_on: Date.current - 20))
      ).once
      expect(Sentry).not_to have_received(:capture_message).with("Arena::RebalanceService skipped trade", anything)
    end

    it "spends the proceeds on the book's picks" do
      described_class.call(round: round, on: Date.current)

      expect(round.reload.positions.status_open.count).to eq(5)
      expect(round.cash_balance).to be_within(1).of(0)
    end
  end

  context "with a held asset whose whole category stopped quoting" do
    let(:silent) { create(:commodity, symbol: "XX=F") }
    let!(:held) { create(:arena_position, round: round, asset: silent, shares: 10, entry_price: 40) }

    before do
      create(:stock_value, asset: silent, date: Date.current - 20, base_price: 50)
      allow(Sentry).to receive(:initialized?).and_return(true)
      allow(Sentry).to receive(:capture_message)
    end

    it "keeps it, carried at its last close, and reports the refused sell" do
      described_class.call(round: round, on: Date.current)
      round.reload

      expect(held.reload).to be_status_open
      bought = round.positions.status_open.where.not(asset: silent)
      invested = bought.sum { |position| position.shares * position.entry_usd_price }
      expect(round.snapshots.sole.total_value).to be_within(0.01).of(invested + round.cash_balance + 500)
      expect(Sentry).to have_received(:capture_message).with(
        "Arena::RebalanceService skipped trade",
        hash_including(extra: hash_including(reason: "stale_price", symbol: "XX=F"))
      )
    end
  end

  context "with a pick whose newest bar repeats the previous session" do
    let(:frozen) { create(:stock, symbol: "FROZEN") }
    let(:closes) { [100, 100, 100, 100, 130, 130] }

    before do
      closes.each_with_index do |close, i|
        create(:stock_value, asset: frozen, date: Date.current - (5 - i).days, base_price: close, volume: 74_000)
      end
      allow(Sentry).to receive(:initialized?).and_return(true)
      allow(Sentry).to receive(:capture_message)
    end

    it "skips the buy and reports it" do
      described_class.call(round: round, on: Date.current)

      expect(round.reload.positions.where(asset: frozen)).not_to exist
      expect(Sentry).to have_received(:capture_message).with(
        "Arena::RebalanceService skipped trade",
        hash_including(extra: hash_including(reason: "frozen_price", side: "buy", symbol: "FROZEN"))
      )
    end

    context "with a holding of it that falls out of the book" do
      let(:closes) { [100, 100, 100, 100, 105, 105] }

      it "still sells it at that close" do
        held = create(:arena_position, round: round, asset: frozen, shares: 10, entry_price: 100)

        described_class.call(round: round, on: Date.current)

        expect(held.reload).to have_attributes(status: "closed", exit_price: 105)
      end
    end
  end

  context "with a held FX pair" do
    let(:round) { create(:arena_round, agent: agent, cash_balance: 0, starting_cash: 100_000) }
    let(:pair) { with_final_close(create(:foreign_exchange, symbol: "EURJPY=X", quote_currency: "JPY"), 300) }
    let!(:position) do
      create(:arena_position, round: round, asset: pair, shares: 200, entry_price: 100, entry_usd_price: 100)
    end

    it "sells it at the next rebalance, crediting the proceeds net of FX slippage" do
      described_class.call(round: round, on: Date.current)

      expect(position.reload).to have_attributes(status: "closed", exit_price: 300, exit_date: Date.current)
      expect(round.trades.side_sell.sole).to have_attributes(asset: pair, cash_delta: 59_940)
    end
  end

  context "with a pick denominated in a foreign currency" do
    let(:eur_rate) { 1.1 }
    let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 1 }) }
    let(:round) { create(:arena_round, agent: agent, cash_balance: 100_000, starting_cash: 100_000) }

    before do
      pair = create(:asset, symbol: "EURUSD=X", currency: "USD",
                            assetable: build(:assets_foreign_exchange, base_currency: "EUR", quote_currency: "USD"))
      create(:stock_value, asset: pair, date: Date.current, open: eur_rate, high: eur_rate, low: eur_rate, close: eur_rate)
    end

    it "buys shares from the USD-converted price while keeping the native entry_price" do
      eur_asset = stock_with_final_close("EURTOP", 500, currency: "EUR") # by far the strongest momentum

      described_class.call(round: round, on: Date.current)
      round.reload

      position = round.positions.status_open.sole
      trade = round.trades.side_buy.sole
      expect(position.asset).to eq(eur_asset)
      expect(position.entry_price).to eq(500) # native EUR close, not converted
      expect(trade.price).to eq(500)

      usd_close = 500 * eur_rate
      expect(position.shares).to be_within(1).of(100_000 / usd_close)
      expect(trade.cash_delta).to be_within(1).of(-100_000)
    end

    it "records the USD entry price the ledger paid, matching the buy trade's cost net of fee" do
      stock_with_final_close("EURTOP", 500, currency: "EUR")

      described_class.call(round: round, on: Date.current)

      position = round.positions.status_open.sole
      trade = round.trades.side_buy.sole
      expect(position.entry_usd_price).to eq(550) # 500 EUR × 1.1
      expect((position.shares * position.entry_usd_price) + trade.fee).to be_within(0.01).of(trade.cash_delta.abs)
    end

    it "converts sell proceeds from a held foreign position at the rate of the trade date" do
      eur_asset = stock_with_final_close("EURHELD", 90, currency: "EUR") # weak, will be displaced
      holding = create(:arena_position, round: round, asset: eur_asset, shares: 10, entry_price: 80)
      stock_with_final_close("USDTOP", 500) # by far the strongest momentum, displaces the EUR holding

      described_class.call(round: round, on: Date.current)
      holding.reload

      expect(holding).to be_status_closed
      expect(holding.exit_price).to eq(90) # native EUR close, not converted

      sell_trade = round.trades.side_sell.find_by(asset: eur_asset)
      usd_close = 90 * eur_rate
      slippage = Arena::FeeSchedule.for("stock").slippage_bps / Arena::FeeSchedule::BPS
      expected_proceeds = 10 * usd_close * (1 - slippage)
      expect(sell_trade.cash_delta).to be_within(0.1).of(expected_proceeds)
    end
  end

  context "with no FX rate available for a pick's currency" do
    let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 1 }) }
    let(:round) { create(:arena_round, agent: agent, cash_balance: 100_000, starting_cash: 100_000) }

    it "skips the buy, leaves cash unchanged, and reports to Sentry" do
      exotic = stock_with_final_close("EXOTICTOP", 500, currency: "XYZ") # top pick, no XYZ->USD rate exists
      allow(Sentry).to receive(:initialized?).and_return(true)
      expect(Sentry).to receive(:capture_message).with(
        "Arena::RebalanceService skipped trade",
        hash_including(level: :warning, extra: hash_including(reason: "missing_fx_rate", symbol: "EXOTICTOP"))
      )

      expect { described_class.call(round: round, on: Date.current) }
        .not_to(change { round.reload.cash_balance })
      expect(round.positions.status_open.where(asset: exotic)).not_to exist
      expect(round.trades_count).to eq(0)
    end
  end

  context "with a held company bought out for cash" do
    let(:bought) { create(:stock, symbol: "GONE") }
    let!(:held) { create(:arena_position, round: round, asset: bought, shares: 10, entry_price: 70) }

    before do
      stub_const("AssetTakeover::REGISTRY",
                 { "GONE" => AssetTakeover.new(symbol: "GONE", closed_on: Date.current - 11, cash_per_share: 73.to_d) })
      create(:stock_value, asset: bought, date: Date.current - 12, base_price: 72.99)
      allow(Sentry).to receive(:initialized?).and_return(true)
      allow(Sentry).to receive(:capture_message)
    end

    it "closes the position at the cash paid per share, fee-free, without reporting a skipped trade" do
      described_class.call(round: round, on: Date.current)

      expect(held.reload).to have_attributes(status: "closed", exit_price: 73, exit_date: Date.current)
      expect(round.trades.side_sell.find_by(asset: bought)).to have_attributes(price: 73, cash_delta: 730, fee: 0)
      expect(Sentry).not_to have_received(:capture_message)
    end

    context "with no FX rate for the payout's currency" do
      let(:bought) { create(:stock, symbol: "GONE", currency: "XYZ") }

      it "keeps the position and reports the refused cash-out once" do
        described_class.call(round: round, on: Date.current)

        expect(held.reload).to be_status_open
        expect(Sentry).to have_received(:capture_message).with(
          "Arena::RebalanceService skipped trade", hash_including(extra: hash_including(reason: "missing_fx_rate"))
        ).once
      end
    end

    it "spends the payout on the book's picks" do
      described_class.call(round: round, on: Date.current)

      expect(round.reload.positions.status_open.count).to eq(5)
      expect(round.cash_balance).to be_within(1).of(0)
    end
  end

  context "with an implausible day-over-day price move" do
    it "skips the buy, reports to Sentry, and still buys the other picks" do
      corrupt = create(:stock, symbol: "CORRUPT")
      [100, 100, 100, 100, 100, 1600].each_with_index do |close, i|
        create(:stock_value, asset: corrupt, date: Date.current - (5 - i).days, base_price: close)
      end

      allow(Sentry).to receive(:initialized?).and_return(true)
      expect(Sentry).to receive(:capture_message).with(
        "Arena::RebalanceService skipped trade",
        hash_including(level: :warning, extra: hash_including(reason: "implausible_move", symbol: "CORRUPT"))
      )

      described_class.call(round: round, on: Date.current)
      round.reload

      expect(round.positions.status_open.where(asset: corrupt)).not_to exist
      expect(round.positions.status_open.count).to eq(4) # the 4 next-strongest picks fill the other slots
    end
  end

  context "with shares whose market is closed on the day" do
    let(:friday) { Date.new(2026, 12, 18) }
    let(:saturday) { friday + 1 }
    let(:round) { create(:arena_round, agent: agent, started_on: friday - 4, ends_on: friday + 2) }
    let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", config: { "top_n" => 2 }) }
    let!(:fallen_share) { priced(create(:stock, symbol: "FELL"), 80, until_day: friday) }
    let!(:fallen_coin) { priced(create(:crypto, symbol: "FELL-USD"), 80, until_day: saturday) }
    let!(:best_share) { priced(create(:stock, symbol: "BEST"), 200, until_day: friday) }
    let!(:good_coin) { priced(create(:crypto, symbol: "GOOD-USD"), 150, until_day: saturday) }

    def priced(asset, last_close, until_day:)
      ((until_day - 6)..until_day).each do |date|
        create(:stock_value, asset: asset, date: date, base_price: date == until_day ? last_close : 100)
      end
      asset
    end

    def trades = round.trades.order(:id).map { |trade| [trade.side, trade.asset, trade.executed_on] }

    it "sells only what is open, and waits for the best pick instead of taking the next one" do
      [fallen_share, fallen_coin].each { |asset| create(:arena_position, round: round, asset: asset) }

      described_class.call(round: round, on: saturday)

      expect(trades).to eq([["sell", fallen_coin, saturday]])
      expect(round.positions.status_open.map(&:asset)).to eq([fallen_share])
    end

    it "keeps a closed pick's share of the cash until its market opens", :aggregate_failures do
      described_class.call(round: round, on: saturday)

      expect(trades).to eq([["buy", good_coin, saturday]])
      expect(round.reload.cash_balance).to eq(50_000)

      monday = friday + 3
      [best_share, good_coin].each { |asset| create(:stock_value, asset: asset, date: monday, base_price: 200) }
      described_class.call(round: round, on: monday)

      expect(trades.last).to eq(["buy", best_share, monday])
      expect(round.reload.cash_balance).to eq(0)
    end

    it "trades at the last close on a round's first day" do
      round.update!(started_on: saturday)

      described_class.call(round: round, on: saturday)

      expect(trades).to eq([["buy", best_share, saturday], ["buy", good_coin, saturday]])
    end

    context "with a user's own rules, which otherwise keep to days with a price" do
      let(:above_fifty) do
        { "indicator_kind" => "sma", "period" => 20, "output" => "value", "comparator" => "is_above", "threshold" => 50 }
      end
      let(:agent) do
        create(:arena_agent, strategy_key: "custom_rules",
                             config: { "top_n" => 2, "symbols" => %w[BEST], "buy" => [above_fifty], "sell" => [],
                                       "rank_by" => "strongest" })
      end

      it "trades at the last close on a round's first day" do
        ((friday - 26)..(friday - 7)).each { |date| create(:stock_value, asset: best_share, date: date) }
        round.update!(started_on: saturday)

        described_class.call(round: round, on: saturday)

        expect(trades).to eq([["buy", best_share, saturday]])
      end
    end

    context "with the best pick's prices stopped while other shares go on" do
      let(:monday) { friday + 3 }
      let!(:next_share) { priced(create(:stock, symbol: "NEXT"), 130, until_day: friday) }

      before do
        [monday, monday + 1].each do |date|
          { good_coin => 150, next_share => 130 }.each do |asset, close|
            create(:stock_value, asset: asset, date: date, base_price: close)
          end
        end
      end

      it "waits for it one weekday, then gives its place to the next pick", :aggregate_failures do
        described_class.call(round: round, on: monday)
        expect(trades).to eq([["buy", good_coin, monday]])

        described_class.call(round: round, on: monday + 1)
        expect(trades.last).to eq(["buy", next_share, monday + 1])
      end

      it "passes over it on a round's first day too" do
        round.update!(started_on: monday + 1)

        described_class.call(round: round, on: monday + 1)

        expect(round.positions.map(&:asset)).to contain_exactly(good_coin, next_share)
      end

      it "keeps a holding of it, which has no price to sell at" do
        create(:arena_position, round: round, asset: best_share)

        described_class.call(round: round, on: monday + 1)

        expect(round.positions.status_open.map(&:asset)).to include(best_share)
      end
    end

    it "buys nothing for a book with more holdings than its size, while their market is closed" do
      [fallen_share, *create_list(:stock, 2)].each do |share|
        priced(share, 80, until_day: friday) unless share == fallen_share
        create(:arena_position, round: round, asset: share)
      end

      expect { described_class.call(round: round, on: saturday) }.not_to(change { round.trades.count })
    end
  end

  # With a non-zero hysteresis band (year horizon → band 5, top_n 5 → tolerance
  # top 10) a held position is only sold once it slips past the tolerated rank.
  context "with hysteresis (year horizon, sticky membership)" do
    # R1 (highest) .. R12 (lowest) by momentum, all ranked above the S0..S5 fixtures.
    let(:ranked) do
      (1..12).map { |i| stock_with_final_close("R#{i}", 200 - ((i - 1) * 5)) }
    end
    let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "year", config: { "top_n" => 5 }) }
    let(:round) do
      create(:arena_round, agent: agent, horizon: "year", cash_balance: 100_000, starting_cash: 100_000)
    end

    def hold(asset)
      create(:arena_position, round: round, asset: asset, shares: 100, entry_price: 50)
    end

    before { ranked } # materialize the universe

    it "keeps holdings that slipped only within the band, trading nothing" do
      [3, 4, 5, 6, 7].each { |rank| hold(ranked[rank - 1]) } # ranks 3..7, all tolerated

      expect { described_class.call(round: round, on: Date.current) }
        .not_to(change { round.reload.trades_count }.from(0))

      held = round.positions.status_open.map { |p| p.asset.symbol }
      expect(held).to match_array(%w[R3 R4 R5 R6 R7]) # R1/R2 not chased
    end

    it "sells a holding that fell beyond the band and refills the slot with the best non-held pick" do
      [3, 4, 5, 6].each { |rank| hold(ranked[rank - 1]) } # ranks 3..6, tolerated
      stale = hold(ranked[10]) # rank 11, beyond the top-10 tolerance

      described_class.call(round: round, on: Date.current)
      round.reload

      expect(stale.reload).to be_status_closed
      expect(round.trades_count).to eq(2) # one sell + one buy
      held = round.positions.status_open.map { |p| p.asset.symbol }
      expect(held).to match_array(%w[R1 R3 R4 R5 R6]) # R1 fills the freed slot
    end
  end

  # Pins the month band (3): top_n 5 → tolerance top 8. Rank 8 is kept, rank 9 sold.
  context "with the month horizon band boundary" do
    let(:ranked) do
      (1..12).map { |i| stock_with_final_close("R#{i}", 200 - ((i - 1) * 5)) }
    end
    let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "month", config: { "top_n" => 5 }) }
    let(:round) do
      create(:arena_round, agent: agent, horizon: "month", cash_balance: 100_000, starting_cash: 100_000)
    end

    before { ranked }

    it "keeps a holding at rank top_n + 3 but sells one at rank top_n + 4" do
      [5, 6, 7, 8, 9].each { |rank| create(:arena_position, round: round, asset: ranked[rank - 1], shares: 100) }

      described_class.call(round: round, on: Date.current)

      held = round.reload.positions.status_open.map { |p| p.asset.symbol }
      expect(held).to include("R8")     # rank 8 = top_n + 3, within band
      expect(held).not_to include("R9") # rank 9 = top_n + 4, beyond band → sold
    end
  end
end
