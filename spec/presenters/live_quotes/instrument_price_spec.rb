# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::InstrumentPrice do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  describe "#day_chart" do
    let(:evening) { Time.utc(2026, 12, 23, 21) }

    # By the source the price fell from 125 to 100, and by our closes, adjusted for a huge dividend, it rose from 80.
    def dashed_close(asset, days: [Date.new(2026, 12, 22), Date.new(2026, 12, 23)])
      travel_to(evening + 7.hours)
      seed_asset_values(asset, days) { |_date, i| { close: [80.0, 100.0][i] } }
      asset.refresh_price_cache!
      points = [3, 2, 1].map { |hours| [(evening - hours.hours).to_i, 100.0 + hours] }
      quote = live_quote(asset.symbol, price: 100.0, previous_close: 125.0, points: points, at: evening,
                                       opens_at: evening - 6.5.hours, closes_at: evening)
      described_class.new(asset: asset, quote: quote).day_chart.previous_close
    end

    it "has its dashed line where the stored change of a share or a fund puts it", :aggregate_failures do
      expect(dashed_close(create(:stock))).to eq(80)
      expect(dashed_close(create(:etf))).to eq(80)
    end

    it "keeps the source's previous close until ours is stored, and for what pays no dividend", :aggregate_failures do
      expect(dashed_close(create(:stock), days: [Date.new(2026, 12, 22)])).to eq(125)
      expect(dashed_close(create(:foreign_exchange))).to eq(125)
    end
  end

  context "with a price of a Sunday evening" do
    before { travel_to(Time.utc(2026, 12, 27, 23, 20)) }

    def sunday_price(category, last_close: Date.new(2026, 12, 25), **)
      asset = create(category, current_price: 1.2796, current_price_date: last_close)
      quote = live_quote(asset.symbol, price: 1.2787, at: 1.minute.ago, closes_at: Time.utc(2026, 12, 29), **)
      described_class.new(asset: asset, quote: quote)
    end

    def currency_price(**) = sunday_price(:foreign_exchange, zone: "Europe/London", **)

    it "shows it over the close that the source dates that Sunday for some currencies", :aggregate_failures do
      pound = currency_price(last_close: Date.new(2026, 12, 27))

      expect(pound).to have_attributes(price: 1.2787, status: :live)
      expect(pound).to be_today
    end

    it "counts it in Monday, as neither currencies nor futures close on Sundays", :aggregate_failures do
      prices = [currency_price, sunday_price(:commodity)]

      expect(prices.map(&:date)).to all(eq(Date.new(2026, 12, 28)))
      expect(prices.map { |price| price.day_in_progress.date }).to all(eq(Date.new(2026, 12, 28)))
    end

    it "promises no chart of a currency, as the source still draws its Friday", :aggregate_failures do
      expect(currency_price(opens_at: 5.minutes.ago)).not_to be_chart_expected
      expect(sunday_price(:commodity, opens_at: 5.minutes.ago)).to be_chart_expected
    end
  end

  describe "#low_and_high" do
    def low_and_high(category, opened: 10.minutes.ago, **)
      asset = create(category, current_price: 100, current_price_date: Date.yesterday)
      described_class.new(asset: asset, quote: live_quote(asset.symbol, low: 99.0, high: 111.0, opens_at: opened, **)).low_and_high
    end

    before { travel_to(Time.utc(2026, 12, 23, 17)) }

    it "is the session's, of assets whose own day it is", :aggregate_failures do
      %i[stock etf index crypto].each { |category| expect(low_and_high(category)).to eq([99, 111]) }
      %i[foreign_exchange commodity interest_rate].each { |category| expect(low_and_high(category)).to be_nil }
    end

    it "is left out in the first ten minutes, on the day of a split and without both", :aggregate_failures do
      expect(low_and_high(:stock, opened: 599.seconds.ago)).to be_nil
      expect(low_and_high(:stock, previous_close: 25.0)).to be_nil
      expect(low_and_high(:stock, low: 0.0)).to be_nil
      expect(low_and_high(:stock, high: nil)).to be_nil
    end
  end

  describe "#day_in_progress" do
    def day_in_progress(asset, at:, last_close:, previous_close: 100.0, zone: "America/New_York", **)
      travel_to(at)
      asset.update!(current_price: 100, current_price_date: last_close)
      quote = live_quote(asset.symbol, price: 104.123456, previous_close: previous_close, zone: zone, **)
      described_class.new(asset: asset, quote: quote).day_in_progress
    end

    let(:monday) { Time.utc(2026, 12, 14, 17) }
    let(:friday) { Date.new(2026, 12, 11) }

    it "is today's bar at the price of the moment, as a close would be stored" do
      expect(day_in_progress(create(:stock), at: monday, last_close: friday))
        .to eq(Assets::Value::Bar.new(date: Date.new(2026, 12, 14), close: BigDecimal("104.1235")))
    end

    it "has the day's low and high, no nearer than the price, for an asset whose own they are", :aggregate_failures do
      range = { at: monday, last_close: friday, low: 99.5, high: 104.0 }

      expect(day_in_progress(create(:stock), **range)).to have_attributes(low: 99.5, high: BigDecimal("104.1235"))
      expect(day_in_progress(create(:stock), **range, low: 104.2, high: 104.3))
        .to have_attributes(low: BigDecimal("104.1235"), high: 104.3)
      expect(day_in_progress(create(:commodity), **range, previous_close: 100.0)).to have_attributes(low: nil, high: nil)
    end

    it "waits for the close of the day before", :aggregate_failures do
      tokyo = { at: Time.utc(2026, 12, 15, 0, 30), zone: "Asia/Tokyo" }
      share = create(:stock, symbol: "7203.T")

      expect(day_in_progress(share, **tokyo, last_close: friday, previous_close: 103.0)).to be_nil
      expect(day_in_progress(share, **tokyo, last_close: Date.new(2026, 12, 14))).to be_present
    end

    it "sees that a market had a holiday since its last close", :aggregate_failures do
      after_christmas = { at: Time.utc(2026, 12, 28, 17), last_close: Date.new(2026, 12, 24), previous_close: 100.05 }

      expect(day_in_progress(create(:stock), **after_christmas)).to be_present
      expect(day_in_progress(create(:index), **after_christmas)).to be_present
      expect(day_in_progress(create(:commodity), **after_christmas)).to be_nil
    end

    it "takes a coin's weekend into account", :aggregate_failures do
      expect(day_in_progress(create(:crypto), at: monday, last_close: friday, zone: "UTC")).to be_nil
      expect(day_in_progress(create(:crypto), at: monday, last_close: Date.new(2026, 12, 13), zone: "UTC").day_before).to be_nil
    end

    context "with the close of the day before not stored yet" do
      let(:saturday) { { last_close: Date.new(2026, 12, 12), previous_close: 101.123456, zone: "UTC", low: 99.0, high: 111.0 } }

      it "adds a coin's from its quote, without a high and low", :aggregate_failures do
        sunday, today = day_in_progress(create(:crypto), at: monday, **saturday).days

        expect(sunday).to eq(Assets::Value::Bar.new(date: Date.new(2026, 12, 13), close: BigDecimal("101.1235")))
        expect(today).to have_attributes(date: Date.new(2026, 12, 14), close: BigDecimal("104.1235"), low: nil, high: nil)
      end

      it "waits for the source to start the day over, and leaves the other assets to their closes", :aggregate_failures do
        expect(day_in_progress(create(:crypto), at: monday, **saturday, opens_at: monday - 599.seconds)).to be_nil
        %i[foreign_exchange commodity stock].each do |category|
          expect(day_in_progress(create(category), at: monday + 2.days, last_close: Date.new(2026, 12, 14), previous_close: 101.0)).to be_nil
        end
      end

      it "compares the day with no record, as that of the day before is unknown", :aggregate_failures do
        travel_to(monday)
        coin = create(:crypto)
        seed_asset_values(coin, (Date.new(2025, 6, 1)..saturday[:last_close]).to_a) { |_date, i| { close: 100 + (i % 2) } }
        live = lambda do
          coin.refresh_price_cache!
          described_class.new(asset: coin, quote: live_quote(coin.symbol, zone: "UTC"))
        end

        expect(live.call).to have_attributes(day_in_progress: be_present, change_in_progress: nil, largest_since: nil)
        seed_asset_values(coin, [Date.new(2026, 12, 13)]) { { close: 100 } }
        expect(live.call).to have_attributes(change_in_progress: be_within(0.001).of(10), largest_since: be_present)
      end
    end
  end
end
