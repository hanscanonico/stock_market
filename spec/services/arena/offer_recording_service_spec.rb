# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::OfferRecordingService do
  let(:agent) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:candidates) do
    [offered("NVDA", "Momentum Rider", "Breakout Hunter"), offered("PL", "Dog Catcher"), offered("KO", "All Weather"),
     offered("RBLX", held: true)]
  end

  before { %w[NVDA PL KO RBLX].each { |symbol| create(:stock, symbol: symbol) } }

  def offers = Arena::Offer.joins(:asset).order("assets.symbol").pluck("assets.symbol", :analysts, :chosen)

  def decision(on: Date.new(2026, 11, 2), status: "succeeded", owner: agent, picks: %w[RBLX KO PL NVDA], top_n: 3,
               offered: candidates)
    create(:arena_decision, agent: owner, as_of: on, status: status, picks: picks.map { |symbol| { "symbol" => symbol } },
                            input_payload: { "portfolio" => { "top_n" => top_n }, "candidates" => offered })
  end

  it "keeps the names not held yet, by analyst key, and whether they were among the first top_n" do
    decision
    described_class.call

    expect(offers).to eq([["KO", ["all_weather"], true], ["NVDA", %w[momentum_5d bollinger_breakout], false],
                          ["PL", ["dog_of_week"], true]])
  end

  it "skips a name with no instrument of its own" do
    decision(offered: [*candidates, offered("GONE", "Dog Catcher")])

    expect { described_class.call }.to change(Arena::Offer, :count).from(0).to(3)
  end

  it "fills in the decisions still without offers, and records none twice", :aggregate_failures do
    decision
    described_class.call
    decision(on: Date.new(2026, 11, 3))

    expect { described_class.call }.to change(Arena::Offer, :count).by(3)
    expect { described_class.call }.not_to change(Arena::Offer, :count)
  end

  it "reports a decision it can't record, and records the next ones", :aggregate_failures do
    broken = decision(offered: [nil])
    decision(on: Date.new(2026, 11, 3))
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_exception)

    expect { described_class.call }.to change(Arena::Offer, :count).by(3)
    expect(Sentry).to have_received(:capture_exception).with(instance_of(NoMethodError),
                                                             extra: { arena_decision_id: broken.id })
  end

  it "records nothing for a failed decision, nor for a member's agent" do
    decision(status: "failed")
    decision(owner: create(:arena_agent, :owned, strategy_key: "assistant_picks"))

    expect { described_class.call }.not_to change(Arena::Offer, :count)
  end
end
