# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::UpcomingTradeEmailsJob do
  include ActiveJob::TestHelper

  include_context "with live quotes"
  include_context "with signals of the day"

  let(:user) { create(:user, :pro) }

  before do
    travel_to(Time.utc(2026, 12, 23, 20, 33))
    price_of("SPY", 120.0, closes_at: Time.utc(2026, 12, 23, 21))
  end

  def deliver
    ActionMailer::Base.deliveries.clear
    described_class.perform_now
    perform_enqueued_jobs
    ActionMailer::Base.deliveries
  end

  def without_mail_server
    server = ActionMailer::Base.delivery_methods[:test]
    ActionMailer::Base.add_delivery_method(:test, Class.new(server) { def deliver!(_mail) = raise(Net::ReadTimeout) })
    yield
  ensure
    ActionMailer::Base.add_delivery_method(:test, server)
  end

  it "sends each user one email with the trades to come, once a day", :aggregate_failures do
    create(:arena_follow, user: user, example_key: "breakout")
    create(:arena_follow, user: user, example_key: "rsi_30_70")
    create(:arena_follow, user: (other = create(:user)), example_key: "rsi_30_70")

    emails = deliver
    expect(emails.map(&:to)).to contain_exactly([user.email], [other.email])
    expect(emails.map(&:subject)).to contain_exactly("2 strategies you follow are about to trade",
                                                     "“RSI 30 to 70” is about to sell the S&P 500 (SPY)")
    expect(deliver).to be_empty
  end

  it "leaves out what the free plan no longer covers" do
    create(:arena_follow, user: user, example_key: "breakout")
    create(:arena_follow, user: user, example_key: "rsi_30_70")
    user.update!(plan: :free)

    expect(deliver.map(&:subject)).to eq(["“Breakout” is about to buy the S&P 500 (SPY)"])
  end

  it "goes on with the other users after one fails", :aggregate_failures do
    create(:arena_follow, user: user, example_key: "breakout")
    create(:arena_follow, user: (other = create(:user)), example_key: "breakout")
    allow(Arena::FollowMailer).to receive(:upcoming).and_call_original
    allow(Arena::FollowMailer).to receive(:upcoming).with(user, anything).and_raise("no mail server")

    expect(deliver.map(&:to)).to eq([[other.email]])
  end

  context "with the test run on that close, the next day" do
    def sell_and_tell
      travel_to(Time.utc(2026, 12, 24, 12))
      test = Arena::Backtest.find_by(example_key: "rsi_30_70")
      test.update!(data_through: "2026-12-23")
      test.rounds.first.update!(trades: [{ "executed_on" => "2026-12-23", "side" => "sell" }])
      ActionMailer::Base.deliveries.clear
      perform_enqueued_jobs { Arena::FollowEmailsJob.perform_now }
      ActionMailer::Base.deliveries.map(&:subject)
    end

    before { create(:arena_follow, user: user, example_key: "rsi_30_70") }

    it "leaves the announced trade out of the email of 12:00 UTC", :aggregate_failures do
      expect(deliver.size).to eq(1)
      expect(sell_and_tell).to be_empty
    end

    it "tells it at 12:00 UTC if the announcement couldn't be sent", :aggregate_failures do
      without_mail_server { expect { deliver }.to raise_error(Net::ReadTimeout) }

      expect(sell_and_tell).to eq(["“RSI 30 to 70” sold the S&P 500 (SPY)"])
    end
  end

  it "tries again at the next run an email that couldn't be sent", :aggregate_failures do
    create(:arena_follow, user: user, example_key: "breakout")
    without_mail_server { expect { deliver }.to raise_error(Net::ReadTimeout) }

    expect(deliver.map(&:subject)).to eq(["“Breakout” is about to buy the S&P 500 (SPY)"])
    expect(deliver).to be_empty
  end

  it "says nothing to a user who hasn't had the news of the last close" do
    create(:arena_follow, user: user, example_key: "rsi_30_70").update_columns(held: false, seen_through: last_close - 1)

    expect(deliver).to be_empty
  end

  context "with emails that wait in the queue" do
    before do
      create(:arena_follow, user: user, example_key: "breakout")
      described_class.perform_now
      ActionMailer::Base.deliveries.clear
    end

    it "sends one, though both runs queued theirs" do
      travel_to(Time.utc(2026, 12, 23, 20, 48))
      price_of("SPY", 120.0, closes_at: Time.utc(2026, 12, 23, 21))
      described_class.perform_now
      perform_enqueued_jobs

      expect(ActionMailer::Base.deliveries.size).to eq(1)
    end

    it "sends none once the close is past, and leaves the trade to the email of 12:00 UTC", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 21, 1))
      perform_enqueued_jobs

      expect(ActionMailer::Base.deliveries).to be_empty
      expect(user.arena_follows.sole.announced_on).to be_nil
    end
  end

  it "sends nothing with current prices switched off" do
    create(:arena_follow, user: user, example_key: "breakout")
    Flipper.disable(:live_quotes)

    expect(deliver).to be_empty
  end

  it "runs in the last half hour before the hour" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"]
    minutes, hour, = schedule.dig("arena_upcoming_trade_emails", "schedule").split

    expect([minutes.split(",").map(&:to_i), hour]).to match([all(be_between(31, 50)), "*"])
  end
end
