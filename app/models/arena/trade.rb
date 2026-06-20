# frozen_string_literal: true

module Arena
  # A single executed buy or sell within a round — the per-trade ledger behind a
  # round's trades_count. price is in the asset's native currency; cash_delta is
  # the signed USD impact on the round's cash (negative on a buy, positive on a
  # sell), and fee is the friction charged on this trade.
  class Trade < ApplicationRecord
    SIDES = %w[buy sell].freeze

    belongs_to :round, class_name: "Arena::Round", foreign_key: :arena_round_id, inverse_of: :trades
    belongs_to :asset

    enum :side, SIDES.index_with { |s| s }, prefix: true

    validates :side, :shares, :price, :fee, :cash_delta, :executed_on, presence: true
  end
end
