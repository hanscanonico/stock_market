# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::FollowEmailsJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user, :pro) }

  def follow(owner, key, held: false)
    test = Arena::Backtest.find_by(example_key: key) ||
           create(:arena_backtest, :example, example_key: key, example_symbol: "SPY", sides: { "2025-04-30" => "buy" })
    create(:arena_follow, user: owner, example_key: key).tap { |row| row.update_columns(held: held, seen_through: "2025-04-29") }
    test
  end

  def deliver
    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs { described_class.perform_now }
    ActionMailer::Base.deliveries
  end

  it "sends each user one email with the strategies that moved, once", :aggregate_failures do
    follow(user, "golden_cross")
    follow(user, "breakout")
    follow(user, "rsi_30_70", held: true)
    follow(other = create(:user), "golden_cross")

    emails = deliver
    expect(emails.map(&:to)).to contain_exactly([user.email], [other.email])
    several = emails.find { |email| email.to == [user.email] }
    expect(several.subject).to eq("2 strategies you follow bought or sold")
    expect(several.text_part.decoded).to include("Golden cross", "Breakout")
    expect(several.text_part.decoded).not_to include("RSI")
    expect(deliver).to be_empty
  end

  it "emails a user back on the free plan about the oldest strategy only, and never about the old moves of the rest",
     :aggregate_failures do
    follow(user, "golden_cross")
    follow(user, "breakout")
    user.update!(plan: :free)

    expect(deliver.map(&:subject)).to eq(["“Golden cross” bought the S&P 500 (SPY)"])
    user.update!(plan: :pro)
    expect(deliver).to be_empty
  end

  it "says so in an email of its own if an announced trade didn't come", :aggregate_failures do
    follow(user, "golden_cross")
    follow(user, "breakout", held: true)
    user.arena_follows.find_by(example_key: "breakout").announce!(Date.new(2025, 4, 30), after: Date.new(2025, 4, 29))
    Arena::Backtest.find_by(example_key: "breakout").rounds.first.update!(trades: [{ "executed_on" => "2025-04-01", "side" => "buy" }])

    expect(deliver.map(&:subject)).to contain_exactly("“Golden cross” bought the S&P 500 (SPY)",
                                                      "“Breakout” didn't trade the S&P 500 (SPY) after all")
    expect(deliver).to be_empty
  end

  it "goes on with the other users after one fails", :aggregate_failures do
    follow(user, "golden_cross")
    follow(other = create(:user), "golden_cross")
    allow(Arena::FollowMailer).to receive(:moves).and_call_original
    allow(Arena::FollowMailer).to receive(:moves).with(user, anything).and_raise("no mail server")

    expect(deliver.map(&:to)).to eq([[other.email]])
  end

  it "runs after the tests are renewed" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"]
    hours = %w[arena_example_backtests arena_follow_emails].map { |task| schedule.dig(task, "schedule").split.second.to_i }

    expect(hours).to eq([11, 12])
  end
end
