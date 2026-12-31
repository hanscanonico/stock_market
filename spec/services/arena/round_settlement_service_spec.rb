# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::RoundSettlementService do
  let(:settle_on) { Date.current }
  let(:round) { create(:arena_round, cash_balance: 1_000, starting_cash: 10_000) }
  let(:fresh) { create(:stock, symbol: "FRESH") }

  before do
    create(:stock_value, asset: fresh, date: settle_on, base_price: 100)
    create(:arena_position, round: round, asset: fresh, shares: 50)
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  it "settles at the book's USD value and snapshots it" do
    described_class.call(round: round, settle_on: settle_on)

    expect(round.reload).to have_attributes(status: "settled", final_value: 6_000, return_pct: -40)
    expect(round.snapshots.sole).to have_attributes(date: settle_on, total_value: 6_000)
    expect(Sentry).not_to have_received(:capture_message)
  end

  it "keeps what each holding was settled at, as no sale books it" do
    described_class.call(round: round, settle_on: settle_on)

    expect(round.positions.sole).to have_attributes(status: "open", shares: 50, settled_usd_value: 5_000)
  end

  it "stores what the S&P 500 returned over the round's days" do
    spy = create(:etf, symbol: "SPY")
    create(:stock_value, asset: spy, date: settle_on - 7, base_price: 500)
    create(:stock_value, asset: spy, date: settle_on, base_price: 510)
    round.update!(started_on: settle_on - 7)

    described_class.call(round: round, settle_on: settle_on)

    expect(round.reload.benchmark_return_pct).to eq(2)
  end

  it "settles without a benchmark return if the S&P 500 has no price" do
    described_class.call(round: round, settle_on: settle_on)

    expect(round.reload).to have_attributes(status: "settled", benchmark_return_pct: nil)
  end

  context "with a held asset whose newest bar repeats the previous session" do
    it "values it at that close without reporting a carry" do
      frozen = create(:stock, symbol: "FROZEN")
      [settle_on - 1, settle_on].each { |date| create(:stock_value, asset: frozen, date: date, base_price: 15, volume: 0) }
      create(:arena_position, round: round, asset: frozen, shares: 100)

      described_class.call(round: round, settle_on: settle_on)

      expect(round.reload.final_value).to eq(7_500)
      expect(Sentry).not_to have_received(:capture_message)
    end
  end

  context "with a held asset that stopped quoting" do
    let(:gone) { create(:stock, symbol: "GONE") }

    before do
      create(:stock_value, asset: gone, date: settle_on - 30, base_price: 80)
      create(:arena_position, round: round, asset: gone, shares: 50)
    end

    it "settles on schedule at its last close" do
      described_class.call(round: round, settle_on: settle_on)

      expect(round.reload).to have_attributes(status: "settled", final_value: 10_000)
    end

    it "reports the carried position to Sentry once" do
      described_class.call(round: round, settle_on: settle_on)

      expect(Sentry).to have_received(:capture_message).once.with(
        "Arena round settled on carried prices",
        hash_including(level: :warning, extra: hash_including(
          round_id: round.id, carried: [{ symbol: "GONE", reason: "stale_price", priced_on: settle_on - 30 }]
        ))
      )
    end
  end
end
