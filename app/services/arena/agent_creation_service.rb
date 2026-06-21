# frozen_string_literal: true

module Arena
  # Builds and persists a user-created agent from form params: validates the
  # strategy, clamps its tunable params to the registry's bounds, derives the
  # horizon from the chosen visibility, and applies the frictionless toggle.
  # Returns the (saved or invalid) Arena::Agent so the controller can branch.
  class AgentCreationService
    include Callable

    def initialize(user:, params:)
      @user = user
      @params = params
    end

    def call
      agent = build_agent
      persist(agent)

      # Private (continuous) agents are a sandbox — kick off their first round
      # immediately (off the request path; a full universe scan is too heavy to
      # run inline). Public agents join their cohort on the next DailyJob turn.
      Arena::OpenAgentRoundJob.perform_later(agent) if agent.persisted? && agent.continuous?
      agent
    end

    private

    def build_agent
      @user.arena_agents.new(
        name: @params[:name].to_s.strip,
        strategy_key: strategy_key,
        horizon: horizon,
        public: public?,
        config: config,
        active: true
      )
    end

    # Persist, retrying the rare slug race where two identical names committed
    # concurrently both pass the uniqueness check and one INSERT then loses.
    # Clearing the slug lets the before_validation hook pick the next free one.
    def persist(agent)
      attempts = 0
      begin
        agent.save
      rescue ActiveRecord::RecordNotUnique
        attempts += 1
        raise if attempts >= 3

        agent.slug = nil
        retry
      end
    end

    def strategy_key
      @params[:strategy_key].to_s
    end

    def public?
      ActiveModel::Type::Boolean.new.cast(@params[:public])
    end

    def horizon
      public? ? @params[:horizon].to_s : Arena::Agent::CONTINUOUS
    end

    def config
      return {} unless Arena::StrategyRegistry.keys.include?(strategy_key)

      entry = Arena::StrategyRegistry.fetch(strategy_key)
      built = clamp_params(entry.params, @params[:config] || {})
      built["frictionless"] = ActiveModel::Type::Boolean.new.cast(@params[:frictionless])
      # universe_category is a fixed strategy property, not user-tunable — stamp it
      # so UniverseService narrows the universe for niche strategies (e.g. goldbug).
      built["universe_category"] = entry.universe_category if entry.universe_category
      built
    end

    # Keep only known param keys, coerce to integers, and clamp to [min, max].
    def clamp_params(schema, submitted)
      schema.each_with_object({}) do |(key, bounds), acc|
        raw = submitted[key.to_s] || submitted[key]
        value = (raw.presence || bounds[:default]).to_i
        acc[key.to_s] = value.clamp(bounds[:min], bounds[:max])
      end
    end
  end
end
