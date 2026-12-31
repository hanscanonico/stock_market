# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ShortlistChoicesService do
  let(:monday) { Date.new(2026, 11, 2) }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus") }
  let(:haiku) { create(:arena_agent, strategy_key: "claude_haiku") }

  def result(agents = [opus, haiku]) = described_class.call(agent_ids: agents.map(&:id))
  def offer(model, analyst) = result.offers.find { |row| row.model == model && row.analyst == analyst }
  def total(model) = result.totals.find { |row| row.model == model }

  it "counts the names offered, and those among the first top_n picks, by model and analyst", :aggregate_failures do
    decide(opus, on: monday, top_n: 2,
                 candidates: [offered("NVDA", "Momentum Rider"), offered("AMD", "Momentum Rider"),
                              offered("KO", "All Weather")],
                 picks: %w[NVDA KO AMD])
    decide(haiku, on: monday, model: "claude-haiku-5-5", candidates: [offered("NVDA", "Momentum Rider")], picks: [])

    expect(offer("claude-opus-5-5", "momentum_5d")).to have_attributes(offered: 2, chosen: 1)
    expect(offer("claude-opus-5-5", "all_weather")).to have_attributes(offered: 1, chosen: 1)
    expect(offer("claude-haiku-5-5", "momentum_5d")).to have_attributes(offered: 1, chosen: 0)
    expect(total("claude-opus-5-5")).to have_attributes(decisions: 1, chosen: 2, rising: 1, falling: 0, since: monday)
  end

  it "leaves out the names the agent already held, chosen or not", :aggregate_failures do
    decide(opus, on: monday, candidates: [offered("NVDA", "Momentum Rider", held: true), offered("TSLA", held: true),
                                          offered("AMD", "Momentum Rider")],
                 picks: %w[NVDA TSLA AMD])

    expect(offer("claude-opus-5-5", "momentum_5d")).to have_attributes(offered: 1, chosen: 1)
    expect(total("claude-opus-5-5")).to have_attributes(chosen: 1)
  end

  it "counts a name that two analysts offered for both, and once among the chosen", :aggregate_failures do
    decide(opus, on: monday, candidates: [offered("PL", "Dog Catcher", "Mean Reverter")], picks: %w[PL])

    expect([offer("claude-opus-5-5", "dog_of_week"), offer("claude-opus-5-5", "oversold_rsi")])
      .to all(have_attributes(offered: 1, chosen: 1))
    expect(total("claude-opus-5-5")).to have_attributes(chosen: 1, rising: 0, falling: 1)
  end

  it "keeps the versions of a model apart" do
    decide(opus, on: monday, candidates: [offered("PL", "Dog Catcher")], picks: %w[PL])
    decide(opus, on: monday + 1, model: "claude-opus-5-6", candidates: [offered("PL", "Dog Catcher")], picks: [])

    expect(result.totals.map { |row| [row.model, row.chosen] })
      .to contain_exactly(["claude-opus-5-5", 1], ["claude-opus-5-6", 0])
  end

  it "leaves out failed decisions and the agents not asked for" do
    create(:arena_decision, :failed, agent: opus, as_of: monday,
                                     input_payload: { "portfolio" => { "top_n" => 5 },
                                                      "candidates" => [offered("PL", "Dog Catcher")] })
    Arena::OfferRecordingService.call
    decide(haiku, on: monday, model: "claude-haiku-5-5", candidates: [offered("PL", "Dog Catcher")], picks: %w[PL])

    expect(result([opus]).totals).to be_empty
  end

  it "finds nothing without agents" do
    expect(described_class.call(agent_ids: [])).to have_attributes(offers: [], totals: [])
  end
end
