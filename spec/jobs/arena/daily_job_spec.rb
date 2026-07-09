# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::DailyJob do
  def stock_with_history(symbol, closes, start_date)
    asset = create(:stock, symbol: symbol)
    closes.each_with_index do |close, i|
      create(:stock_value, asset: asset, date: start_date + i.days, base_price: close)
    end
    asset
  end

  let(:day1) { Date.current - 1 }

  it "opens a round and allocates on the first run" do
    3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
    agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "day", config: { "top_n" => 2 })

    described_class.perform_now

    round = agent.reload.current_round
    expect(round.started_on).to eq(day1)
    expect(round.positions.status_open.count).to eq(2)
  end

  context "when the day advances" do
    it "settles the previous round and opens a fresh one" do
      assets = Array.new(3) { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "day", config: { "top_n" => 2 })
      described_class.perform_now # opens the day1 round

      assets.each { |asset| create(:stock_value, asset: asset, date: Date.current, base_price: 130) }
      described_class.perform_now # settles day1, opens today's round

      settled = agent.rounds.where(status: "settled")
      expect(settled.count).to eq(1)
      expect(settled.first.rank).to eq(1)
      expect(agent.current_round.started_on).to eq(Date.current)
    end
  end

  context "with a continuous (private) agent" do
    it "opens exactly one round that never settles across runs" do
      assets = Array.new(3) { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      agent = create(:arena_agent, :private_agent, strategy_key: "momentum_5d", config: { "top_n" => 2 })

      described_class.perform_now # opens the rolling round on day1
      first_round = agent.reload.current_round

      assets.each { |asset| create(:stock_value, asset: asset, date: Date.current, base_price: 130) }
      described_class.perform_now # rebalances, never settles

      expect(agent.rounds.count).to eq(1)
      expect(agent.rounds.where(status: "settled")).to be_empty
      expect(agent.current_round).to eq(first_round)
      expect(first_round.reload.ends_on).to be_nil
    end
  end

  context "when an agent's turn raises" do
    it "reports the exception to Sentry with context and still processes other agents" do
      3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      failing_agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "day", config: { "top_n" => 2 })
      healthy_agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "day", config: { "top_n" => 2 })

      # already_supported_by_sentry_integration? is sentry-rails' own ActiveJob wrapper check
      # (invoked by perform_now before our job body runs); it calls into the real Sentry client,
      # which isn't actually configured in test — stub it out so only our app-level Sentry calls below are exercised.
      allow_any_instance_of(described_class).to receive(:already_supported_by_sentry_integration?).and_return(true)
      allow(Sentry).to receive(:initialized?).and_return(true)
      expect(Sentry).to receive(:capture_exception).with(
        instance_of(RuntimeError),
        hash_including(extra: hash_including(agent_id: failing_agent.id, agent_slug: failing_agent.slug,
                                             horizon: "day"))
      )
      allow(Arena::RoundOpeningService).to receive(:call).and_call_original
      allow(Arena::RoundOpeningService).to receive(:call).with(agent: failing_agent, on: anything)
                                                         .and_raise(RuntimeError, "boom")

      described_class.perform_now

      expect(failing_agent.reload.current_round).to be_nil
      expect(healthy_agent.reload.current_round).to be_present
    end
  end
end
