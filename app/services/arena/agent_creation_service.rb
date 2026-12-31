# frozen_string_literal: true

module Arena
  # Returns the agent saved or invalid, so the controller can branch on it.
  class AgentCreationService
    include Callable

    def initialize(user:, params:)
      @user = user
      @params = params
    end

    def call
      agent = build_agent
      gone = Asset.retired.where(symbol: agent.universe_symbols).order(:symbol).pluck(:symbol)
      gone.any? ? refuse(agent, gone) : persist(agent)

      # Public agents join their cohort on the next Arena::DailyJob turn.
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

    # Not in Recipe, which a backtest shares: that one replays the days when they were quoted.
    def refuse(agent, gone)
      agent.validate
      agent.errors.add(:base, :no_longer_quoted, symbols: gone.to_sentence, count: gone.size)
    end

    # Retries the slug race (two identical names both passing the uniqueness check); clearing the slug
    # lets before_validation pick the next free one.
    def persist(agent)
      attempts = 0
      begin
        @user.with_lock { agent.save } # so two tabs cannot both pass the agent limit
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
      ActiveModel::Type::Boolean.new.cast(@params[:public]) || false
    end

    def horizon
      public? ? @params[:horizon].to_s : Arena::Agent::CONTINUOUS
    end

    def config
      Arena::StrategyRegistry.config_for(strategy_key, @params[:config] || {}, frictionless: @params[:frictionless])
    end
  end
end
