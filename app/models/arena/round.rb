# frozen_string_literal: true

module Arena
  # One contest round for an agent: $100k allocated at the start of a shared
  # calendar window, marked-to-market and settled at the window's end.
  class Round < ApplicationRecord
    STATUSES = %w[open settled].freeze
    RETURN_PCT_LIMIT = BigDecimal("99999999.9999") # numeric(12,4) bound; settlement must never raise RangeError

    belongs_to :agent, class_name: "Arena::Agent", foreign_key: :arena_agent_id, inverse_of: :rounds
    has_many :positions, class_name: "Arena::Position", foreign_key: :arena_round_id,
                         inverse_of: :round, dependent: :destroy
    has_many :trades, class_name: "Arena::Trade", foreign_key: :arena_round_id,
                      inverse_of: :round, dependent: :destroy
    has_many :snapshots, class_name: "Arena::Snapshot", foreign_key: :arena_round_id,
                         inverse_of: :round, dependent: :destroy

    enum :status, STATUSES.index_with { |s| s }, prefix: true

    validates :horizon, :started_on, :starting_cash, :status, presence: true
    validates :ends_on, presence: true, unless: -> { horizon == Arena::Agent::CONTINUOUS }

    # Mark-to-market settlement: return is net of fees (already charged on trades).
    def settle!(final_value:)
      pct = starting_cash.to_d.zero? ? 0 : ((final_value - starting_cash) / starting_cash * 100)
      update!(final_value: final_value, return_pct: pct.to_d.clamp(-RETURN_PCT_LIMIT, RETURN_PCT_LIMIT),
              status: "settled")
    end
  end
end
