# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PushUpcomingTradesJob do
  include ActiveJob::TestHelper

  include_context "with live quotes"
  include_context "with signals of the day"

  let(:user) { create(:user, :pro) }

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
                                   body: "$120.00 on Dec 23, 2026, 3:33 PM in New York\n" \
                                         "These tests use fake money. This isn't advice to buy or sell.",
                                   path: "/alpha-arena/examples/rsi-30-70/spy" }])
  end

  it "sums up several, and opens the page that lists them" do
    create(:arena_follow, user: user, example_key: "breakout")

    expect(notifications).to eq([{ title: "2 strategies you follow are about to trade", path: "/indicator_alerts",
                                   body: "“RSI 30 to 70” is about to sell the S&P 500 (SPY)\n" \
                                         "“Breakout” is about to buy the S&P 500 (SPY)" }])
  end

  it "says nothing once the close has passed" do
    expect(notifications { travel_to(Time.utc(2026, 12, 23, 21, 1)) }).to be_empty
  end
end
