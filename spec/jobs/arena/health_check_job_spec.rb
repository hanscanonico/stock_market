# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::HealthCheckJob do
  let(:today) { Date.yesterday } # the last day that is over

  before do
    stock = create(:stock)
    [today - 1, today].each { |date| create(:stock_value, asset: stock, date: date, base_price: 100) } # the job's clock
    skip_sentry_job_wrapper(described_class)
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
  end

  context "with an active agent's round still open past its ends_on" do
    it "alerts to Sentry" do
      agent = create(:arena_agent, active: true)
      create(:arena_round, agent: agent, started_on: today - 3, ends_on: today - 2, status: "open")

      described_class.perform_now

      expect(Sentry).to have_received(:capture_message).with(/1 rounds still open past ends_on/, level: :error)
    end
  end

  it "does not alert for a deactivated agent's lingering round" do
    agent = create(:arena_agent, active: false)
    create(:arena_round, agent: agent, started_on: today - 3, ends_on: today - 2, status: "open")

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "does not alert for a continuous round (ends_on: nil)" do
    agent = create(:arena_agent, :private_agent, active: true)
    create(:arena_round, agent: agent, horizon: "continuous", started_on: today - 3, ends_on: nil, status: "open")

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
  end

  it "does not alert for a round still within its window" do
    agent = create(:arena_agent, active: true)
    create(:arena_round, agent: agent, started_on: today - 1, ends_on: today, status: "open")

    described_class.perform_now

    expect(Sentry).not_to have_received(:capture_message)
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
