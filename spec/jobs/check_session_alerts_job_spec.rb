# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckSessionAlertsJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:today) { Date.new(2026, 12, 23) }
  let(:user) { create(:user, :pro) }
  let(:asset) { create(:stock, symbol: "AAPL", currency: "USD") }

  # A Wednesday at noon in New York, after 30 closes at 100.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    seed_asset_values(asset, Array.new(30) { |i| today - 30 + i }) { { close: 100 } }
    allow(RefreshLiveQuotesJob).to receive(:perform_now)
  end

  # The average of 19 closes at 100 and of a price above it stays below that price.
  def crossing(**)
    create(:indicator_alert, user: user, asset: asset, indicator_kind: "sma", period: 20, comparator: "crosses_above",
                             threshold: 100.5, during_session: true, **)
  end

  def quoted_at(price, **) = publish(live_quote("AAPL", price: price, previous_close: 100.0, **))

  it "sends one email a user once an indicator crosses at the current price", :aggregate_failures do
    alerts = [crossing, crossing(threshold: 100.8)]
    waiting = crossing(threshold: 101.5)
    quoted_at(120.0)
    price = { asset_id: asset.id, price: 120.0, at: Time.current.in_time_zone("America/New_York") }

    expect { 2.times { described_class.perform_now } }
      .to have_enqueued_mail(IndicatorAlertMailer, :triggered).with(user, match_array(alerts.map(&:id)), [price]).once
      .and have_enqueued_job(PushAlertsJob).with(user, match_array(alerts.map(&:id)), kind: "indicator", prices: [price]).once
    expect(alerts.map { |alert| alert.reload.last_triggered_bar_on }).to all(eq(today))
    expect(alerts.first.last_value).to eq(101)
    expect(waiting.reload.last_triggered_at).to be_nil
  end

  it "reads the day's high and low, from ten minutes after the opening", :aggregate_failures do
    alert = crossing(indicator_kind: "donchian_channels", output: "upper", threshold: 124)
    crossing(indicator_kind: "donchian_channels", output: "lower", comparator: "crosses_below", threshold: 50)
    quoted_at(120.0, low: 99.0, high: 125.0, opens_at: 9.minutes.ago)
    expect { described_class.perform_now }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)

    quoted_at(120.0, low: 99.0, high: 125.0, opens_at: 10.minutes.ago)
    price = { asset_id: asset.id, price: 120.0, low: 99.0, high: 125.0, at: Time.current.in_time_zone("America/New_York") }
    expect { described_class.perform_now }
      .to have_enqueued_mail(IndicatorAlertMailer, :triggered).with(user, [alert.id], [price])
    expect(alert.reload.last_value).to eq(125)
  end

  it "leaves the close of the same day nothing to add" do
    crossing(cooldown_hours: 1)
    quoted_at(120.0)
    described_class.perform_now
    seed_asset_values(asset, [today]) { { close: 121 } }
    asset.refresh_price_cache!
    travel_to(Time.utc(2026, 12, 25, 7))

    expect { EvaluateIndicatorAlertsJob.perform_now }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
  end

  context "with a market open around the clock" do
    let(:coin) { create(:crypto, symbol: "BTC-USD", currency: "USD") }

    before { seed_asset_values(coin, Array.new(30) { |i| today - 30 + i }) { { close: 100 } } }

    def check(time, close: nil, **)
      travel_to(time)
      seed_asset_values(coin, [time.to_date - 1]) { { close: close } } if close
      coin.refresh_price_cache!
      publish(live_quote("BTC-USD", price: 120.0, previous_close: 100.0, zone: "UTC",
                                    opens_at: time.beginning_of_day, closes_at: time.end_of_day, **))
      described_class.perform_now
    end

    it "leaves the cooldown its hours across midnight", :aggregate_failures do
      alert = crossing(asset: coin, comparator: "is_above")
      expect { check(Time.utc(2026, 12, 23, 23, 54)) }.to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
      expect { check(Time.utc(2026, 12, 24, 4, 19), close: 120) }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
      expect { check(Time.utc(2026, 12, 24, 23, 54)) }.to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
      expect(alert.reload.last_triggered_bar_on).to eq(Date.new(2026, 12, 24))
    end

    it "takes the close of the day before from the quote until it is stored", :aggregate_failures do
      alert = crossing(asset: coin, comparator: "is_above")
      expect { check(Time.utc(2026, 12, 24, 0, 9)) }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
      price = { asset_id: coin.id, price: 120.0, at: Time.utc(2026, 12, 24, 0, 10).in_time_zone("UTC"), close_before: 110.0 }
      expect { check(Time.utc(2026, 12, 24, 0, 10), previous_close: 110.0) }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).with(user, [alert.id], [price])
      # 18 closes at 100, one at 110 and the price of 120.
      expect(alert.reload).to have_attributes(last_value: 101.5, last_triggered_bar_on: Date.new(2026, 12, 24))
      email = IndicatorAlertMailer.triggered(user, [alert.id], [price])
      expect(email.text_part.decoded).to include("101.5")
    end

    it "leaves a high and low out until those of the day before are stored", :aggregate_failures do
      alert = crossing(asset: coin, indicator_kind: "donchian_channels", output: "upper", threshold: 124)
      expect { check(Time.utc(2026, 12, 24, 4), low: 99.0, high: 125.0) }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
      expect { check(Time.utc(2026, 12, 24, 10, 34), close: 100, low: 99.0, high: 125.0) }
        .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
      expect(alert.reload.last_value).to eq(125)
    end
  end

  it "announces once what gold crosses on a Sunday evening and is still past on Monday", :aggregate_failures do
    gold = create(:commodity, symbol: "GC=F", currency: "USD")
    seed_asset_values(gold, Array.new(40) { |i| Date.new(2026, 11, 2) + i }.select(&:on_weekday?)) { { close: 100 } }
    alert = crossing(asset: gold)
    check = lambda do |time, opening|
      travel_to(time)
      publish(live_quote("GC=F", price: 120.0, opens_at: opening, closes_at: Time.utc(2026, 12, 15, 5)))
      described_class.perform_now
    end

    expect { check.call(Time.utc(2026, 12, 13, 23, 30), Time.utc(2026, 12, 13, 23)) }
      .to have_enqueued_mail(IndicatorAlertMailer, :triggered).once
    expect { check.call(Time.utc(2026, 12, 14, 23, 35), Time.utc(2026, 12, 14, 5)) }
      .not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
    expect(alert.reload.last_triggered_bar_on).to eq(Date.new(2026, 12, 14))
  end

  it "leaves the others to the daily closes", :aggregate_failures do
    crossing(during_session: false)
    crossing(active: false)
    crossing(last_triggered_at: 1.hour.ago)
    quoted_at(120.0)

    expect { described_class.perform_now }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
  end

  it "waits for a price made while the market is open" do
    crossing
    quoted_at(120.0, opens_at: 5.hours.ago, closes_at: 1.hour.ago, at: 61.minutes.ago)

    expect { described_class.perform_now }.not_to have_enqueued_mail(IndicatorAlertMailer, :triggered)
  end

  it "asks for no price without an alert to check" do
    crossing(during_session: false)
    described_class.perform_now

    expect(RefreshLiveQuotesJob).not_to have_received(:perform_now)
  end
end
