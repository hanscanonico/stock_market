# frozen_string_literal: true

module Arena
  # A holding within a round. entry_price/exit_price are in the asset's native
  # currency; USD normalization happens at valuation time.
  class Position < ApplicationRecord
    STATUSES = %w[open closed].freeze

    belongs_to :round, class_name: "Arena::Round", foreign_key: :arena_round_id, inverse_of: :positions
    belongs_to :asset

    enum :status, STATUSES.index_with { |s| s }, prefix: true

    validates :shares, :entry_price, :entry_date, :status, presence: true
  end
end
