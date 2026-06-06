# frozen_string_literal: true

module Arena
  # A house or user-created competitor in Alpha Arena. House agents are public and
  # compete on the leaderboard within a fixed horizon. User agents may be public
  # (same as house) or private — a personal sandbox that runs in "continuous" mode:
  # one rolling round that rebalances daily and never settles.
  class Agent < ApplicationRecord
    HORIZONS = %w[day week month year].freeze # competitive (leaderboard) horizons
    CONTINUOUS = "continuous"                        # private sandbox mode (no settlement)
    ALL_HORIZONS = (HORIZONS + [CONTINUOUS]).freeze
    AGENT_LIMIT = 10                                 # max agents per user

    belongs_to :user, optional: true
    has_many :rounds, class_name: "Arena::Round", foreign_key: :arena_agent_id,
                      inverse_of: :agent, dependent: :destroy

    enum :horizon, ALL_HORIZONS.index_with { |h| h }, prefix: true

    scope :active, -> { where(active: true) }
    scope :listed, -> { where(public: true) }

    validates :name, :slug, :strategy_key, :horizon, presence: true
    validates :slug, uniqueness: true
    validates :strategy_key, inclusion: { in: Arena::StrategyRegistry.keys }
    validate :horizon_matches_visibility
    validate :within_agent_limit, on: :create, if: :user_id?

    before_validation :assign_slug, on: :create, if: -> { slug.blank? && name.present? }

    RESERVED_SLUGS = %w[agents new edit].freeze

    # Strategy value object resolved from strategy_key + config.
    def strategy
      @strategy ||= Arena::StrategyRegistry.build(self)
    end

    def continuous?
      horizon == CONTINUOUS
    end

    def current_round
      rounds.find_by(status: "open")
    end

    def wins
      rounds.where(rank: 1).count
    end

    def average_return
      rounds.where(status: "settled").average(:return_pct)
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
      return if horizon.blank?

      valid = if public?
                HORIZONS.include?(horizon)
              else
                horizon == CONTINUOUS
              end
      errors.add(:horizon, :invalid) unless valid
    end

    def within_agent_limit
      return if user.nil?
      return if user.arena_agents.count < AGENT_LIMIT

      errors.add(:base, :agent_limit_reached, limit: AGENT_LIMIT)
    end
  end
end
