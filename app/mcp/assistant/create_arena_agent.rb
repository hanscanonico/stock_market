# frozen_string_literal: true

module Assistant
  class CreateArenaAgent < Tool
    include Condition
    include StrategyTerms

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
      params = { **strategy_params(strategy, settings), name: name, public: public_round.present?,
                                                        horizon: public_round }
      agent = Arena::AgentCreationService.call(user: user, params: params)
      refuse(agent) unless agent.persisted?

      { arena_agent: "created", agent: agent.name, **strategy_of(agent), public: agent.public?, round: agent.horizon,
        money: "fake", page: address_of(:alpha_arena_agent_path, slug: agent.slug) }
    end

    private

    def refuse(agent)
      raise Refusal, over_the_limit if limit && agent.errors.of_kind?(:base, :agent_limit_reached)
      raise Refusal, only_on_pro if agent.errors.of_kind?(:base, :public_needs_pro)

      raise Refusal, I18n.t("assistant.no_agent", reason: agent.errors.full_messages.to_sentence)
    end

    def limit = Entitlement.arena_agent_limit(user)
    def only_on_pro = I18n.t("assistant.limits.public_agents", url: pricing_url)

    def over_the_limit
      I18n.t("assistant.limits.arena_agents", count: limit, url: pricing_url, agents: address_of(:arena_agents_path))
    end
  end
end
