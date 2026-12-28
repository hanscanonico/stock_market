# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::HealthCheckJob do
  let(:today) { Date.yesterday } # the last day that is over

  before do
    stock = create(:stock)
    [today - 1, today].each { |date| create(:stock_value, asset: stock, date: date, base_price: 100) } # the job's clock
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  def open_round(agent, valued_on: today, **)
    round = create(:arena_round, agent: agent, status: "open", **)
    create(:arena_snapshot, round: round, date: valued_on)
  end

  context "with an active agent's round still open past its ends_on" do
    it "alerts to Sentry" do
      agent = create(:arena_agent, active: true)
      open_round(agent, started_on: today - 3, ends_on: today - 2)

      described_class.perform_now

      expect(Sentry).to have_received(:capture_message).with(/1 rounds still open past ends_on/, level: :error)
    end
  end

  it "does not alert for a deactivated agent's lingering round" do
    agent = create(:arena_agent, active: false)
    open_round(agent, valued_on: today - 3, started_on: today - 3, ends_on: today - 2)

    expect { described_class.perform_now }.not_to have_enqueued_job(Arena::DailyJob)
    expect(Sentry).not_to have_received(:capture_message)
  end

  it "does not alert for a continuous round (ends_on: nil)" do
    agent = create(:arena_agent, :private_agent, active: true)
    open_round(agent, horizon: "continuous", started_on: today - 3, ends_on: nil)

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "does not alert for a round still within its window" do
    agent = create(:arena_agent, active: true)
    open_round(agent, started_on: today - 1, ends_on: today)

    expect { described_class.perform_now }.not_to have_enqueued_job(Arena::DailyJob)
    expect(Sentry).not_to have_received(:capture_message)
  end

  context "with an agent that had no turn, after a run cut short or never started" do
    it "alerts and runs the day again", :aggregate_failures do
      open_round(create(:arena_agent), started_on: today - 1)
      open_round(create(:arena_agent), started_on: today - 1, valued_on: today - 1)
      create(:arena_agent)

      expect { described_class.perform_now }.to have_enqueued_job(Arena::DailyJob).once
      expect(Sentry).to have_received(:capture_message).with(/2 agents have no value for #{today}/, level: :error)
    end
  end

  it "does not count an agent that waits for its first picks" do
    create(:arena_agent, :private_agent, strategy_key: "assistant_picks")

    expect { described_class.perform_now }.not_to have_enqueued_job(Arena::DailyJob)
    expect(Sentry).not_to have_received(:capture_message)
  end

  it "counts a paused agent only while its last round runs", :aggregate_failures do
    paused = create(:arena_agent, paused_at: 1.week.ago)
    expect { described_class.perform_now }.not_to have_enqueued_job(Arena::DailyJob)

    open_round(paused, started_on: today - 1, valued_on: today - 1)
    expect { described_class.perform_now }.to have_enqueued_job(Arena::DailyJob).once
  end

  it "counts one with a round under way, even if nothing on its new list has traded yet" do
    agent = create(:arena_agent, :private_agent, strategy_key: "assistant_picks")
    open_round(agent, started_on: today - 1, ends_on: nil, valued_on: today - 1)
    create(:arena_decision, agent: agent, as_of: today, picks: [{ symbol: "NEW", asset_id: create(:stock, symbol: "NEW").id }])

    expect { described_class.perform_now }.to have_enqueued_job(Arena::DailyJob).once
  end

  context "with no price data yet" do
    it "returns early without alerting" do
      Asset.update_all(current_price_date: nil)
      agent = create(:arena_agent, active: true)
      create(:arena_round, agent: agent, started_on: today - 3, ends_on: today - 2, status: "open")

      described_class.perform_now

      expect(Sentry).not_to have_received(:capture_message)
    end
  end
end
