# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::MonkeysJob do
  let(:monday) { Date.new(2026, 12, 7) }

  before do
    create(:arena_round, agent: create(:arena_agent, horizon: "week"), started_on: monday, ends_on: monday + 6)
    create(:arena_round, agent: create(:arena_agent, horizon: "month"), started_on: monday, ends_on: monday + 23)
  end

  it "runs on the arena lane" do
    expect(described_class.new.queue_name).to eq("arena")
  end

  it "sets every group of rounds whose band is open against its monkeys, one failure apart", :aggregate_failures do
    allow(Arena::MonkeysService).to receive(:call).and_call_original
    allow(Arena::MonkeysService).to receive(:call).with(hash_including(horizon: "week")).and_raise("no closes")
    allow(Rails.logger).to receive(:error)

    described_class.perform_now

    expect(Arena::MonkeysService).to have_received(:call)
      .with(horizon: "month", started_on: monday, ends_on: monday + 23, fx_rates: an_instance_of(Arena::Replay::FxRates))
    expect(Rails.logger).to have_received(:error).with(/week 2026-12-07 2026-12-13 failed: no closes/)
  end

  it "reads nothing once every band has closed" do
    [["week", 6], ["month", 23]].each do |horizon, length|
      create(:arena_monkey_band, horizon: horizon, started_on: monday, ends_on: monday + length, closed_on: monday + length + 1)
    end
    allow(Arena::Replay::FxRates).to receive(:new)

    described_class.perform_now

    expect(Arena::Replay::FxRates).not_to have_received(:new)
  end
end
