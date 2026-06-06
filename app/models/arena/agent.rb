# frozen_string_literal: true

module Arena
  # A house (or, later, user-created) competitor in Alpha Arena. One row per
  # (strategy, horizon) so every contest fields the full roster.
  class Agent < ApplicationRecord
    HORIZONS = %w[day week month year].freeze

    belongs_to :user, optional: true
    has_many :rounds, class_name: "Arena::Round", foreign_key: :arena_agent_id,
                      inverse_of: :agent, dependent: :destroy

    enum :horizon, HORIZONS.index_with { |h| h }, prefix: true

    scope :active, -> { where(active: true) }

    validates :name, :slug, :strategy_key, :horizon, presence: true
    validates :slug, uniqueness: true

    # Strategy value object resolved from strategy_key + config.
    def strategy
      @strategy ||= Arena::StrategyRegistry.build(self)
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
  end
end
