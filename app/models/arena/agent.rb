# frozen_string_literal: true

module Arena
  # Private user agents run in "continuous" mode: one rolling round that rebalances daily and never settles.
  class Agent < ApplicationRecord
    include Ruled

    HORIZONS = %w[week two_weeks three_weeks month two_months year].freeze # competitive (leaderboard) horizons
    SHORTEST_HORIZON = HORIZONS.first # and so the one with the most finished rounds
    CONTINUOUS = "continuous" # private sandbox mode (no settlement)
    ALL_HORIZONS = (HORIZONS + [CONTINUOUS]).freeze

    belongs_to :user, optional: true
    has_many :rounds, class_name: "Arena::Round", foreign_key: :arena_agent_id,
                      inverse_of: :agent, dependent: :destroy
    has_many :decisions, class_name: "Arena::Decision", foreign_key: :arena_agent_id,
                         inverse_of: :agent, dependent: :delete_all

    enum :horizon, ALL_HORIZONS.index_with { |h| h }, prefix: true, validate: { allow_nil: true }

    scope :active, -> { where(active: true) }
    scope :listed, -> { where(public: true) }

    validates :name, :slug, :strategy_key, :horizon, presence: true
    validates :slug, uniqueness: true
    validates :strategy_key, inclusion: { in: Arena::StrategyRegistry.keys }
    validate :horizon_matches_visibility
    validate :public_agents_pay_costs, if: :public?
    validate :strategy_selectable_by_user, if: :user_id?
    validate :within_agent_limit, on: :create, if: :user_id?
    validate :plan_lists_agents, on: :create, if: -> { user_id? && public? }

    before_validation :assign_slug, on: :create, if: -> { slug.blank? && name.present? }

    RESERVED_SLUGS = %w[agents assets backtests claude examples stop-loss take-profit indicator-settings
                        win-rate strategies market-falls last-years-best best-strategy signals trading-costs
                        buy-and-hold skill-or-luck compare portfolios stock-picks follows feed results new edit].freeze

    def strategy
      @strategy ||= Arena::StrategyRegistry.build(self)
    end

    def takes_picks? = Arena::StrategyRegistry.takes_picks?(strategy_key)

    # Before its first round.
    def waits_for
      return :run unless takes_picks?

      decisions.none? ? :picks : :close
    end

    def continuous?
      horizon == CONTINUOUS
    end

    def current_round
      rounds.find_by(status: "open")
    end

    def opens_round_on?(date)
      round = current_round
      round.nil? || Arena::Calendar.period_ended?(horizon, round.started_on, date)
    end

    def trades_on?(date)
      opens_round_on?(date) || Arena::Calendar.rebalance_due?(horizon, current_round.started_on, date)
    end

    def fee_schedule_for(category)
      return Arena::FeeSchedule::FRICTIONLESS if config["frictionless"]

      Arena::FeeSchedule.for(category)
    end

    def to_param
      slug
    end

    private

    def assign_slug
      base = name.parameterize.presence || "agent"
      base = "#{base}-agent" if RESERVED_SLUGS.include?(base)
      self.slug = unique_slug(base)
    end

    def unique_slug(base)
      candidate = base
      n = 2
      while self.class.exists?(slug: candidate)
        candidate = "#{base}-#{n}"
        n += 1
      end
      candidate
    end

    def horizon_matches_visibility
      return unless ALL_HORIZONS.include?(horizon)

      valid = if public?
                HORIZONS.include?(horizon)
              else
                horizon == CONTINUOUS
              end
      errors.add(:horizon, :invalid) unless valid
    end

    def public_agents_pay_costs
      errors.add(:base, :public_without_costs) if config["frictionless"]
    end

    def strategy_selectable_by_user
      return unless Arena::StrategyRegistry.key?(strategy_key)
      return unless Arena::StrategyRegistry.fetch(strategy_key).house_only

      errors.add(:strategy_key, :inclusion)
    end

    def plan_lists_agents
      errors.add(:base, :public_needs_pro) unless Entitlement.publish_arena_agent?(user)
    end

    def within_agent_limit
      return if user.nil?
      return if Entitlement.arena_agent_quota_left?(user)

      errors.add(:base, :agent_limit_reached, count: Entitlement.arena_agent_cap(user))
    end
  end
end
