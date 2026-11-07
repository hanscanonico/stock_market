# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketDataQualityCheckJob do
  include ActiveSupport::Testing::TimeHelpers

  let(:asset) { create(:stock, symbol: "AAPL") }
  let(:yesterday) { Date.current - 1 }

  before do
    # sentry-rails' ActiveJob wrapper would call the unconfigured Sentry client once initialized? is stubbed.
    allow_any_instance_of(described_class).to receive(:already_supported_by_sentry_integration?).and_return(true)
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  def expect_alert(message)
    expect(Sentry).to have_received(:capture_message).once.with("#{described_class.name}: #{message}", level: :error)
  end

  def store_bar(date, close:, open: close, high: close, low: close, stock_splits: 0.0, stored_at: Time.current)
    travel_to(stored_at) do
      create(:stock_value, asset: asset, date: date, open: open, high: high, low: low, close: close,
                           stock_splits: stock_splits)
    end
  end

  it "stays quiet about sound bars stored since yesterday" do
    store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 101.0, low: 99.0, high: 102.0)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "alerts on a new bar with a zero price" do
    store_bar(yesterday, close: 100.0, open: 0.0, low: 0.0)

    described_class.perform_now

    expect_alert("zero prices: AAPL #{yesterday}")
  end

  it "alerts on a new bar whose close is outside the day's range" do
    store_bar(yesterday, close: 105.0).update_columns(open: 100.0, low: 99.0, high: 102.0)

    described_class.perform_now

    expect_alert("closes outside the day's range: AAPL #{yesterday}")
  end

  it "alerts on a one-day move over 50% with no split recorded" do
    store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 4.0)

    described_class.perform_now

    expect_alert("moves over 50% with no split: AAPL #{yesterday} (-96.0%)")
  end

  it "accepts a one-day move over 50% on a recorded split" do
    store_bar(yesterday - 1, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 4.0, stock_splits: 25.0)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "alerts on a new bar more than 31 days after the one before it" do
    store_bar(yesterday - 40, close: 100.0, stored_at: 2.days.ago)
    store_bar(yesterday, close: 101.0)

    described_class.perform_now

    expect_alert("gaps over 31 days: AAPL #{yesterday - 40} to #{yesterday}")
  end

  it "leaves the old history a first import brings alone" do
    store_bar(Date.current - 20, close: 105.0).update_columns(open: 100.0, low: 99.0, high: 102.0)
    store_bar(yesterday, close: 104.0)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "leaves bars stored before yesterday's run alone" do
    store_bar(yesterday - 1, close: 100.0, open: 0.0, low: 0.0, stored_at: 2.days.ago)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "alerts on a configured symbol whose newest bar is over 10 days old" do
    store_bar(Date.current - 11, close: 100.0, stored_at: 11.days.ago)

    described_class.perform_now

    expect_alert("stale symbols: AAPL since #{Date.current - 11}")
  end

  it "leaves a symbol no longer configured alone" do
    asset.update!(symbol: "RETIRED")
    store_bar(Date.current - 11, close: 100.0, stored_at: 11.days.ago)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "joins every problem into one alert" do
    store_bar(Date.current - 11, close: 100.0, stored_at: 11.days.ago)
    create(:stock_value, asset: create(:stock, symbol: "MSFT"), date: yesterday, open: 0.0, high: 50.0, low: 0.0,
                         close: 50.0)

    described_class.perform_now

    expect_alert("zero prices: MSFT #{yesterday}; stale symbols: AAPL since #{Date.current - 11}")
  end
end
