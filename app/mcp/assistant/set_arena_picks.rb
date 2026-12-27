# frozen_string_literal: true

module Assistant
  class SetArenaPicks < Tool
    include AgentFacts

    PICK = {
      type: "object", required: ["symbol"], additionalProperties: false,
      properties: { symbol: SYMBOL, reason: { type: "string", maxLength: Arena::DecisionPrompt::MAX_REASON_LENGTH,
                                              description: "Why, in a sentence" } }
    }.freeze

    tool_name "set_arena_picks"
    title "Pick what an Arena agent holds"
    description "Gives an assistant_picks agent of the user the whole list of what it holds from now on, with fake " \
                "money. It buys what is new on the list and sells what isn't on it any more; an empty list puts it " \
                "all in cash. Each pick gets one of the agent's equal places (top_n), and an empty place stays in " \
                "cash. Picks trade at the closes of the day after you send them (UTC), never at a price already " \
                "known, and stand until you send others. A second list on the same day replaces the first. " \
                "get_arena_brief has what Claude's agents choose from."
    takes({ id: { type: "string", minLength: 1, description: "As list_arena_agents gives it" },
            picks: { type: "array", items: PICK, maxItems: Arena::StrategyRegistry::TOP_N[:max] },
            summary: { type: "string", maxLength: Arena::DecisionPrompt::MAX_RATIONALE_LENGTH,
                       description: "The thinking behind the whole list. The user reads it on the agent's page." } },
          required: %w[id picks])
    annotations(**WRITES)

    def answer(id:, picks:, summary: nil)
      agent = own_agent(clean(id))
      reasons = picks.to_h { |pick| [asset_named(pick[:symbol]), pick[:reason]] }
      list = Arena::SetPicksService.call(agent: agent, picks: reasons, summary: summary, sent_by: assistant_name)
      refuse(list, because: :no_picks) if list.errors.any?

      { agent: agent.name, **changes(agent, reasons.keys), trades_from: list.as_of,
        note: I18n.t("assistant.picks_sent", day: I18n.l(list.as_of, format: :session)), page: page_of(agent) }
    end

    private

    def own_agent(slug)
      user.arena_agents.active.find_by(slug: slug) || raise(NotFound, I18n.t("assistant.unknown_agent", id: slug))
    end

    # Against what it holds now, which another list sent today may be about to change.
    def changes(agent, assets)
      held = Arena::Position.status_open.where(round: agent.current_round).includes(:asset).map(&:asset)
      { picks: assets.map { |asset| AssetFacts.identity(asset) }, empty_places: agent.strategy.top_n - assets.size,
        **{ buys: assets - held, keeps: assets & held, sells: held - assets }.transform_values { it.map(&:symbol) } }
    end
  end
end
