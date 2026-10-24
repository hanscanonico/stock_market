# frozen_string_literal: true

module Arena
  # price is in the asset's native currency; cash_delta is the signed USD impact on the round's cash.
  class Trade < ApplicationRecord
    SIDES = %w[buy sell].freeze

    belongs_to :round, class_name: "Arena::Round", foreign_key: :arena_round_id, inverse_of: :trades
    belongs_to :asset

    enum :side, SIDES.index_with { |s| s }, prefix: true

    validates :side, :shares, :price, :fee, :cash_delta, :executed_on, presence: true
  end
end
