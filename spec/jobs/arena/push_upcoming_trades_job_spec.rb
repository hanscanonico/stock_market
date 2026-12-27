# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PushUpcomingTradesJob do
  include ActiveJob::TestHelper

  include_context "with live quotes"
  include_context "with signals of the day"

  let(:user) { create(:user, :pro) }
  let(:caution) { "Prices can still change before the close. These tests use fake money. This isn't advice to buy or sell." }

  before do
    travel_to(Time.utc(2026, 12, 23, 20, 33))
    price_of("SPY", 120.0, closes_at: Time.utc(2026, 12, 23, 21))
    create(:push_subscription, user: user)
    create(:arena_follow, user: user, example_key: "rsi_30_70")
  end

  # The email leaves first, and marks its trades as told.
  def notifications
    Arena::UpcomingTradeEmailsJob.perform_now
    perform_enqueued_jobs(only: EmailDeliveryJob)
    yield if block_given?
    perform_enqueued_jobs(only: described_class)
    enqueued_jobs.select { |job| job["job_class"] == "PushNotificationJob" }
                 .map { |job| ActiveJob::Arguments.deserialize(job["arguments"]).last }
  end

  it "tells the trade to come at its price, and that the money is fake" do
    expect(notifications).to eq([{ title: "“RSI 30 to 70” is about to sell the S&P 500 (SPY)",
                                   body: "$120.00 on Dec 23, 2026, 3:33 PM in New York\n#{caution}",
                                   path: "/alpha-arena/examples/rsi-30-70/spy", before: Time.utc(2026, 12, 23, 21) }])
  end

  it "sums up several, and opens the page that lists them" do
    create(:arena_follow, user: user, example_key: "breakout")

    expect(notifications).to eq([{ title: "2 strategies you follow are about to trade", path: "/indicator_alerts?member=true",
                                   body: "“RSI 30 to 70” is about to sell the S&P 500 (SPY)\n" \
                                         "“Breakout” is about to buy the S&P 500 (SPY)\n#{caution}",
                                   before: Time.utc(2026, 12, 23, 21) }])
  end

  it "tells a trade once, however late its email is", :aggregate_failures do
    Arena::UpcomingTradeEmailsJob.perform_now
    travel_to(Time.utc(2026, 12, 23, 20, 48))
    price_of("SPY", 121.0, closes_at: Time.utc(2026, 12, 23, 21))
    Arena::UpcomingTradeEmailsJob.perform_now
    expect(enqueued_jobs.count { |job| job["job_class"] == "EmailDeliveryJob" }).to eq(2)

    perform_enqueued_jobs(only: described_class)
    expect(enqueued_jobs.count { |job| job["job_class"] == "PushNotificationJob" }).to eq(1)
  end

  it "names three at most" do
    %w[golden_cross rsi_2].each { |key| store(key, "SPY") }
    %w[breakout golden_cross rsi_2].each { |key| create(:arena_follow, user: user, example_key: key) }
    trades = user.arena_follows.map { |follow| { follow_id: follow.id, price: 120.0, at: Time.current, closes_at: 27.minutes.from_now } }
    described_class.perform_now(user, trades)

    message = ActiveJob::Arguments.deserialize(enqueued_jobs.sole["arguments"]).last
    expect(message).to include(title: "4 strategies you follow are about to trade", body: have_attributes(lines: have_attributes(size: 4)))
  end

  it "says nothing once the close has passed" do
    expect(notifications { travel_to(Time.utc(2026, 12, 23, 21, 1)) }).to be_empty
  end
end
