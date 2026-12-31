# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaWhatDecidedHelper do
  let(:stake) { 100_000.to_d }

  def purchase(name, result)
    Arena::RoundPurchases::Purchase.new(asset: build(:stock, name: name), result: result.to_d,
                                        spent: 20_000, fees: 20, first_bought_on: nil, held: false)
  end

  def round(name) = build(:arena_round, :settled, agent: build(:arena_agent, name: name), final_value: stake)

  def purchases(name, *made)
    winner = round(name)
    list = made.map.with_index { |result, i| purchase("Asset #{i}", result) }
    winner.final_value = stake + list.sum(&:result)
    Arena::RoundPurchases.new(round: winner, purchases: list)
  end

  def verdict(kind, purchases, shared_with: [], costliest: nil)
    Arena::WhatDecided::Verdict.new(kind:, winner: purchases.round, purchases:, shared_with:, costliest:)
  end

  it "says a single purchase decided the round, and that it was also another agent's best" do
    sentence = helper.arena_decided_sentence(verdict(:one_purchase, purchases("Opus", 9_514, -3_000),
                                                     shared_with: [round("Sonnet")]))

    expect(sentence).to eq("One purchase decided this round: Opus gained $9,514 on Asset 0, more than its whole gain. Without " \
                           "it, its return would have been -3.00%. It was also the best purchase of Sonnet.")
  end

  it "gives the best purchase's share of the gain, and the round's costliest purchase" do
    costliest = Arena::WhatDecided::Costliest.new(round: round("Haiku"), purchase: purchase("Zscaler", -2_257))

    sentence = helper.arena_decided_sentence(verdict(:spread, purchases("Opus", 3_000, 1_000), costliest: costliest))

    expect(sentence).to eq("Opus gained the most on Asset 0: $3,000, 75% of its gain. The round's costliest purchase: " \
                           "Haiku lost $2,257 on Zscaler.")
  end

  it "names a losing winner's worst purchase" do
    sentence = helper.arena_decided_sentence(verdict(:lost, purchases("Opus", 500, -900)))

    expect(sentence).to eq("Opus came first but lost money, most of all on Asset 1: $900.")
  end

  it "says it in French" do
    sentence = I18n.with_locale(:fr) { helper.arena_decided_sentence(verdict(:spread, purchases("Opus", 3_000, 1_000))) }

    expect(sentence).to match(/\AOpus a le plus gagné sur Asset 0[[:space:]]:[[:space:]]3[[:space:]]000[[:space:]]\$, soit 75[[:space:]]% de son gain\.\z/)
  end
end
