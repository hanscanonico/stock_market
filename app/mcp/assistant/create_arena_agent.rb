# frozen_string_literal: true

module Assistant
  class CreateArenaAgent < Tool
    include StrategyTerms
    include AgentFacts

    tool_name "create_arena_agent"
    title "Create an Arena agent"
    description "Creates a trading agent that follows a strategy every day from now on, with fake money. " \
                "run_backtest shows first how the same strategy would have done."
    takes({ name: { type: "string", minLength: 1, maxLength: 80 }, strategy: STRATEGY, settings: SETTINGS,
            public_round: { type: "string", enum: Arena::Agent::HORIZONS,
                            description: "Ranks it in public, on Pro, in rounds this long. Private unless given." } },
          required: %w[name strategy])
    annotations(**WRITES, idempotent_hint: false)

    def answer(name:, strategy:, settings: {}, public_round: nil)
      params = strategy_params(strategy, settings)
               .merge(name: name, public: public_round.present?, horizon: public_round)
      agent = Arena::AgentCreationService.call(user: user, params: params)
      refuse(agent, because: :no_agent) unless agent.persisted?

      { arena_agent: "created", **facts_of_agent(agent) }
    end
  end
end
