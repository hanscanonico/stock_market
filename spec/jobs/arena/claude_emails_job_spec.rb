# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ClaudeEmailsJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:thursday) { Date.new(2026, 11, 5) }
  let(:agent) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:round) { create(:arena_round, agent: agent) }
  let!(:user) { create(:user, claude_emails_through: thursday - 1) }

  before { travel_to thursday.in_time_zone("UTC") + 12.hours }

  def trade(on:, round: self.round, asset: create(:stock))
    create(:arena_snapshot, round: round, date: on)
    create(:arena_position, round: round, asset: asset, entry_date: on)
    create(:arena_trade, round: round, asset: asset, executed_on: on)
  end

  def deliver
    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs { described_class.perform_now }
    ActionMailer::Base.deliveries
  end

  it "emails those who asked, once for each day of trades", :aggregate_failures do
    create(:user)
    trade(on: thursday, asset: create(:stock, symbol: "PANW"))
    expect(deliver.map(&:to)).to eq([[user.email]])
    expect(deliver).to be_empty

    trade(on: thursday + 1, asset: create(:stock, symbol: "NET"))
    expect(deliver.map(&:subject)).to eq(["Claude bought NET"])
  end

  it "sends a day once if another run told it in between" do
    trade(on: thursday)
    allow(User).to receive_messages(where: User.all)
    deliver

    expect(deliver).to be_empty
  end

  it "says nothing about days before the emails were switched on" do
    trade(on: thursday - 1)

    expect(deliver).to be_empty
  end

  it "says nothing about the trades of other agents" do
    trade(on: thursday, round: create(:arena_round, agent: create(:arena_agent)))

    expect(deliver).to be_empty
  end

  it "goes on with the other users after one fails" do
    other = create(:user, claude_emails_through: thursday - 1)
    trade(on: thursday)
    allow(Arena::ClaudeMailer).to receive(:moves).and_call_original
    allow(Arena::ClaudeMailer).to receive(:moves).with(user, thursday).and_raise("no mail server")

    expect(deliver.map(&:to)).to eq([[other.email]])
  end

  it "runs after the Arena's daily turn" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"]
    hours = %w[alpha_arena_daily arena_claude_emails].map { |task| schedule.dig(task, "schedule").split.second.to_i }

    expect(hours).to eq([10, 12])
  end
end
