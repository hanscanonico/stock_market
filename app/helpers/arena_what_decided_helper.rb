# frozen_string_literal: true

# The sentence above a finished round's standings, built from Arena::WhatDecided.
module ArenaWhatDecidedHelper
  def arena_decided_sentence(verdict)
    [arena_decided_winner(verdict), arena_decided_shared(verdict), arena_decided_costliest(verdict.costliest)]
      .compact.join(" ")
  end

  def arena_purchase_name(purchase) = purchase.asset.processed_name

  def arena_decided_silence(decided)
    t(decided.silence, scope: "arena.what_decided.silence", winner: decided.winner_round.agent.name)
  end

  def arena_unvalued_note(decided)
    names = decided.unvalued.map { |round| round.agent.name }
    t("arena.what_decided.unvalued", count: names.size, agents: names.to_sentence)
  end

  private

  def arena_decided_winner(verdict)
    purchases = verdict.purchases
    purchase = verdict.kind == :lost ? purchases.worst : purchases.best
    t(verdict.kind, scope: "arena.what_decided.verdict", winner: verdict.winner.agent.name,
                    asset: arena_purchase_name(purchase), money: arena_money(purchase.result.abs),
                    without: arena_pct(purchases.return_without_best_pct),
                    share: arena_share(purchase.result / purchases.result * 100))
  end

  def arena_decided_shared(verdict)
    return if verdict.shared_with.empty?

    t("arena.what_decided.verdict.shared", agents: verdict.shared_with.map { |round| round.agent.name }.to_sentence)
  end

  def arena_decided_costliest(costliest)
    return if costliest.nil?

    t("arena.what_decided.verdict.costliest", asset: arena_purchase_name(costliest.purchase),
                                              agent: costliest.round.agent.name,
                                              money: arena_money(costliest.purchase.result.abs))
  end
end
