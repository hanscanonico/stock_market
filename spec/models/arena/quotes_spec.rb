# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Quotes do
  let(:on) { Date.new(2026, 12, 4) }
  let(:points) { {} }
  let(:rates) { { "USD" => 1.0, "EUR" => 1.1 } }
  let(:market) do
    Struct.new(:points, :rates) do
      def execution_prices(asset_ids, **) = points.slice(*asset_ids)
      def usd_rates(currencies, **) = rates.slice(*currencies)
    end.new(points, rates)
  end
  let(:eur_stock) { build_stubbed(:stock, currency: "EUR") }

  def point(close:, date: on, volume: 1_000, prev_close: close, prev_date: date - 1, prev_volume: 2_000,
            prev_prev_close: prev_close)
    Arena::ExecutionPricesService::PricePoint.new(close: close, date: date, volume: volume, prev_close: prev_close,
                                                  prev_date: prev_date, prev_volume: prev_volume,
                                                  prev_prev_close: prev_prev_close)
  end

  def quote_for(asset)
    described_class.new(market: market, on: on).for([asset]).fetch(asset.id)
  end

  it "converts the day's close to USD at the day's rate" do
    points[eur_stock.id] = point(close: 100)

    expect(quote_for(eur_stock)).to have_attributes(close: 100, date: on, usd_close: 110, reason: nil, trusted?: true)
  end

  context "with a last close older than the staleness limit" do
    it "carries that close at the day's rate and flags it stale" do
      points[eur_stock.id] = point(close: 100, date: on - 8)

      expect(quote_for(eur_stock))
        .to have_attributes(close: 100, date: on - 8, usd_close: 110, reason: "stale_price", trusted?: false)
    end
  end

  context "with a last close exactly at the staleness limit" do
    it "trusts it" do
      points[eur_stock.id] = point(close: 100, date: on - 7)

      expect(quote_for(eur_stock)).to be_trusted
    end
  end

  context "with a day-over-day move beyond ten times" do
    it "carries the previous close and flags the move implausible" do
      points[eur_stock.id] = point(close: 1_600, prev_close: 100)

      expect(quote_for(eur_stock))
        .to have_attributes(close: 100, date: on - 1, usd_close: 110, reason: "implausible_move", trusted?: false)
    end
  end

  context "with a day-over-day fall beyond ten times" do
    it "flags the move implausible" do
      points[eur_stock.id] = point(close: 5, prev_close: 100)

      expect(quote_for(eur_stock)).to have_attributes(close: 100, reason: "implausible_move")
    end
  end

  context "with the day after a one-day spike" do
    it "uses the day's close, which agrees with the bar before the spike, and still flags the move" do
      points[eur_stock.id] = point(close: 100, prev_close: 2_000, prev_prev_close: 100)

      expect(quote_for(eur_stock)).to have_attributes(close: 100, date: on, usd_close: 110, reason: "implausible_move")
    end
  end

  context "with a jump on an asset's second bar" do
    it "carries the first close" do
      points[eur_stock.id] = point(close: 2_000, prev_close: 100, prev_prev_close: nil)

      expect(quote_for(eur_stock)).to have_attributes(close: 100, reason: "implausible_move")
    end
  end

  context "with a stale bar that was itself an implausible move" do
    it "carries the close before the move and flags the price stale" do
      points[eur_stock.id] = point(close: 2_000, date: on - 10, prev_close: 100, prev_prev_close: 100)

      expect(quote_for(eur_stock)).to have_attributes(close: 100, date: on - 11, reason: "stale_price")
    end
  end

  context "with a tenfold move exactly" do
    it "trusts it" do
      points[eur_stock.id] = point(close: 1_000, prev_close: 100)

      expect(quote_for(eur_stock)).to have_attributes(close: 1_000, trusted?: true)
    end
  end

  context "with a single bar and no previous close" do
    it "trusts it" do
      points[eur_stock.id] = point(close: 100, prev_close: nil, prev_date: nil)

      expect(quote_for(eur_stock)).to be_trusted
    end
  end

  context "with a bar that repeats the previous session's close and volume" do
    it "keeps the close and flags it frozen, so only a sell may fill at it" do
      points[eur_stock.id] = point(close: 15, volume: 74_000, prev_volume: 74_000)

      quote = quote_for(eur_stock)

      expect(quote).to have_attributes(close: 15, date: on, usd_close: 16.5, reason: "frozen_price", trusted?: false)
      expect([quote.tradeable?("buy"), quote.tradeable?("sell")]).to eq([false, true])
    end
  end

  context "with an unchanged close on no volume" do
    it "flags the price frozen" do
      points[eur_stock.id] = point(close: 73, volume: 0)

      expect(quote_for(eur_stock)).to have_attributes(reason: "frozen_price")
    end
  end

  context "with a share that moved though nothing traded" do
    it "carries the close before and refuses both sides" do
      points[eur_stock.id] = point(close: 129, volume: 0, prev_close: 100)

      quote = quote_for(eur_stock)

      expect(quote).to have_attributes(close: 100, date: on - 1, usd_close: 110, reason: "untraded_move")
      expect([quote.tradeable?("buy"), quote.tradeable?("sell")]).to eq([false, false])
    end

    it "keeps the day's close after a one-day spike, which is the wrong one" do
      points[eur_stock.id] = point(close: 101, volume: 0, prev_close: 2_000, prev_prev_close: 100)

      expect(quote_for(eur_stock)).to have_attributes(close: 101, reason: "implausible_move")
    end

    it "sells a stale holding at the close before" do
      points[eur_stock.id] = point(close: 129, date: on - 8, volume: 0, prev_close: 100)

      expect(quote_for(eur_stock)).to have_attributes(close: 100, reason: "stale_price")
    end
  end

  context "with a future that settled at a new price though nothing traded" do
    it "trusts it" do
      palladium = build_stubbed(:commodity, symbol: "PA=F", currency: "USD")
      points[palladium.id] = point(close: 80, volume: 0, prev_close: 100)

      expect(quote_for(palladium)).to have_attributes(close: 80, trusted?: true)
    end
  end

  context "with a share whose source never gives a volume" do
    it "trusts its moves" do
      points[eur_stock.id] = point(close: 103, volume: 0, prev_close: 100, prev_volume: 0)

      expect(quote_for(eur_stock)).to be_trusted
    end
  end

  context "with an unchanged close on a new volume" do
    it "trusts it" do
      points[eur_stock.id] = point(close: 73, volume: 1_000, prev_volume: 2_000)

      expect(quote_for(eur_stock)).to be_trusted
    end
  end

  context "with a frozen bar older than the staleness limit" do
    it "flags the price stale" do
      points[eur_stock.id] = point(close: 15, date: on - 8, volume: 0)

      expect(quote_for(eur_stock)).to have_attributes(reason: "stale_price")
    end
  end

  context "with no USD rate for the asset's currency" do
    it "keeps the native close, leaves the USD close unknown and flags the rate" do
      exotic = build_stubbed(:stock, currency: "XYZ")
      points[exotic.id] = point(close: 50)

      expect(quote_for(exotic))
        .to have_attributes(close: 50, date: on, usd_close: nil, reason: "missing_fx_rate", trusted?: false)
    end
  end

  context "with no bar on or before the day" do
    it "knows no price and flags it missing" do
      expect(quote_for(eur_stock))
        .to have_attributes(close: nil, date: nil, usd_close: nil, reason: "missing_price", trusted?: false)
    end
  end

  context "with a zero close" do
    it "flags the price missing" do
      points[eur_stock.id] = point(close: 0)

      expect(quote_for(eur_stock)).to have_attributes(usd_close: nil, reason: "missing_price")
    end
  end

  context "with a cash takeover" do
    let(:bought) { build_stubbed(:stock, symbol: "GONE", currency: "EUR") }

    before do
      stub_const("AssetTakeover::REGISTRY",
                 { "GONE" => AssetTakeover.new(symbol: "GONE", closed_on: on - 10, cash_per_share: 50.to_d) })
      points[bought.id] = point(close: 49, date: on - 11)
    end

    it "trusts the cash paid per share from the closing day, though the last close is stale" do
      expect(quote_for(bought)).to have_attributes(close: 50, date: on - 10, usd_close: 55, reason: nil)
    end

    it "flags the payout unconvertible without the day's rate" do
      rates.delete("EUR")

      expect(quote_for(bought)).to have_attributes(close: 50, usd_close: nil, reason: "missing_fx_rate")
    end

    context "before the closing day" do
      let(:on) { Date.new(2026, 11, 20) }

      before { points[bought.id] = point(close: 49) }

      it "quotes the market close" do
        stub_const("AssetTakeover::REGISTRY",
                   { "GONE" => AssetTakeover.new(symbol: "GONE", closed_on: on + 1, cash_per_share: 50.to_d) })

        expect(quote_for(bought)).to have_attributes(close: 49, reason: nil)
      end
    end
  end
end
