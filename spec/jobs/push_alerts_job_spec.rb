# frozen_string_literal: true

require "rails_helper"

RSpec.describe PushAlertsJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user, :pro) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:devices) { create_list(:push_subscription, 2, user: user) }

  before { create(:push_subscription) }

  def reached(asset = apple, **)
    create(:price_alert, user: user, asset: asset, active: false, price: 350, reached_price: 350.5,
                         reached_on: Date.new(2026, 12, 23), **)
  end

  def messages = enqueued_jobs.select { |job| job["job_class"] == "PushNotificationJob" }.map { |job| ActiveJob::Arguments.deserialize(job["arguments"]) }

  def crossed(asset)
    create(:indicator_alert, user: user, asset: asset, indicator_kind: "rsi", period: 14, output: "value",
                             comparator: "crosses_below", threshold: 30, last_triggered_bar_on: Date.new(2026, 12, 23))
  end

  it "tells each of the user's devices about a price reached", :aggregate_failures do
    described_class.perform_now(user, [reached.id], kind: "price")

    expect(messages.map(&:first)).to match_array(devices)
    expect(messages.map(&:last).uniq.sole)
      .to eq(title: "AAPL: Rose to $350.50", body: "At the close of Dec 23, 2026", path: "/instruments/AAPL")
  end

  it "says nothing of an indicator alert changed since it went off" do
    alert = crossed(apple)
    alert.change(alert.condition.merge("threshold" => 20))
    described_class.perform_now(user, [alert.id], kind: "indicator")

    expect(messages).to be_empty
  end

  it "leaves alone a device turned on with a former key of ours" do
    devices.first.update!(server_key: "former")
    described_class.perform_now(user, [reached.id], kind: "price")

    expect(messages.map(&:first)).to eq([devices.last])
  end

  it "speaks the language of the account" do
    user.update!(locale: "fr")
    described_class.perform_now(user, [reached.id], kind: "price")

    expect(messages.first.last)
      .to eq(title: "AAPL\u00a0: En hausse à 350,50\u00a0$", body: "À la clôture du 23 décembre 2026", path: "/fr/instruments/AAPL")
  end

  it "sums up several alerts in one notification" do
    others = %w[KO PEP MCD].map { |symbol| create(:stock, symbol: symbol, currency: "USD") }
    described_class.perform_now(user, [apple, *others].map { |asset| reached(asset).id }, kind: "price")

    expect(messages.first.last)
      .to eq(title: "4 prices reached: AAPL, KO, PEP…", path: "/indicator_alerts?member=true",
             body: "AAPL: Rose to $350.50\nKO: Rose to $350.50\nPEP: Rose to $350.50")
  end

  it "gives the values that set off an indicator alert", :aggregate_failures do
    seed_asset_values(apple, Array.new(40) { |i| Date.new(2026, 12, 23) - 39 + i }) { |_date, i| { close: 400.0 - i } }
    described_class.perform_now(user, [crossed(apple).id], kind: "indicator")
    expect(messages.first.last)
      .to include(title: "AAPL: RSI (14) crosses below 30", body: a_string_including("Dec 23, 2026"), path: "/instruments/AAPL")

    clear_enqueued_jobs
    price = { asset_id: apple.id, price: 355.25, at: Time.utc(2026, 12, 23, 17).in_time_zone("America/New_York") }
    described_class.perform_now(user, [crossed(apple).id], kind: "indicator", prices: [price])
    expect(messages.first.last[:body]).to include("$355.25")
  end

  it "says nothing of alerts deleted since, nor to a user without a device", :aggregate_failures do
    described_class.perform_now(user, [0], kind: "price")
    user.push_subscriptions.destroy_all
    described_class.perform_now(user, [reached.id], kind: "price")

    expect(messages).to be_empty
  end
end
