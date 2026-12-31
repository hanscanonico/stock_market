# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketEvents::ShowPage do
  let(:stock) { create(:stock, symbol: "NVDA") }

  def seed(asset, closes)
    sessions = (Date.current - (closes.size * 2))..Date.current
    seed_asset_values(asset, sessions.select(&:on_weekday?).last(closes.size)) { |_date, i| { close: closes[i], open: closes[i] } }
  end

  def page(slug, asset = stock) = described_class.new(asset: asset, event: MarketEvent.find(slug))

  describe "the alert it offers" do
    before { seed(stock, [*Array.new(260) { |i| 100 + (i % 3) }, 90]) }

    it "fills in the ready alert of the same condition" do
      expect(page("rsi-under-30").alert.settings).to eq(Indicators::ReadyAlert.fetch(:rsi_oversold))
    end

    it "follows a weekly move through the rate of change over the sessions of a week, which an alert accepts", :aggregate_failures do
      settings = page("falls-10-percent-in-a-week").alert.settings

      expect(settings).to eq(indicator_kind: "roc", period: 5, output: "value", comparator: "crosses_below", threshold: -10)
      expect(build(:indicator_alert, asset: stock, **settings)).to be_valid
      expect(page("rises-15-percent-in-a-week").alert.settings).to include(comparator: "crosses_above", threshold: 15)
    end

    it "waits for the price that a move in a day would reach from the last close", :aggregate_failures do
      expect(page("falls-5-percent-in-a-day").alert.price).to be_within(1e-9).of(85.5)
      expect(page("rises-10-percent-in-a-day").alert.price).to be_within(1e-9).of(99)
    end

    it "waits for the price past the year's other closes", :aggregate_failures do
      expect(page("highest-close-in-a-year").alert.price).to eq(102)
      expect(page("lowest-close-in-a-year").alert.price).to eq(90)
    end

    it "offers no price alert at a level the price already stands at or beyond", :aggregate_failures do
      stock.update!(current_price: 80)

      expect(page("lowest-close-in-a-year").alert).to have_attributes(price: 90, passed: true)
      expect(page("highest-close-in-a-year").alert).to have_attributes(price: 102, passed: false)
      expect(page("falls-5-percent-in-a-day").alert.passed).to be(true)
      expect(page("rsi-under-30").alert.passed).to be(false)
    end

    it "offers none for closes in a row" do
      expect(page("5-lower-closes-in-a-row").alert).to be_nil
    end

    it "offers none on an asset that stopped trading" do
      stock.update!(current_price_date: Date.current - 60)

      expect(page("rsi-under-30").alert).to be_nil
    end
  end

  it "follows the week of a coin in seven sessions" do
    coin = create(:crypto, symbol: "BTC-USD")
    seed(coin, [100] * 50)

    expect(page("falls-10-percent-in-a-week", coin).alert.settings).to include(period: 7)
  end

  describe ".build" do
    it "finds the asset whatever the case of its symbol" do
      stock

      expect(described_class.build(symbol: "nvda", event: "death-cross").asset).to eq(stock)
    end

    it "refuses an unknown asset or event, and an interest rate", :aggregate_failures do
      stock
      create(:interest_rate, symbol: "^TNX")

      expect { described_class.build(symbol: "NOPE", event: "death-cross") }.to raise_error(ActiveRecord::RecordNotFound)
      expect { described_class.build(symbol: "NVDA", event: "nope") }.to raise_error(ActiveRecord::RecordNotFound)
      expect { described_class.build(symbol: "^TNX", event: "death-cross") }.to raise_error(ActiveRecord::RecordNotFound)
      expect { described_class.build(symbol: "NV\0DA", event: "death-cross") }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  it "lets search engines index only the chosen questions", :aggregate_failures do
    expect(page("falls-10-percent-in-a-week")).to be_indexed
    expect(page("falls-5-percent-in-a-week")).not_to be_indexed
    expect(page("death-cross", create(:stock, symbol: "ZZZZ"))).not_to be_indexed
  end
end
