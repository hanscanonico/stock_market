# frozen_string_literal: true

module Arena
  # entry_price/exit_price are in the asset's native currency; entry_usd_price is what the ledger paid per
  # share in USD, net of fee. entry_priced_on is the day of that close, which can be before entry_date.
  class Position < ApplicationRecord
    STATUSES = %w[open closed].freeze

    belongs_to :round, class_name: "Arena::Round", foreign_key: :arena_round_id, inverse_of: :positions
    belongs_to :asset

    enum :status, STATUSES.index_with { |s| s }, prefix: true

    validates :shares, :entry_price, :entry_date, :status, presence: true

    # The close of entry_priced_on that the shares were worked out from.
    def entry_close = restated_from || entry_price

    # The same money at another entry price, as after a split: twice the shares at half the price. Not saved.
    def restate(close)
      before = entry_close
      assign_attributes(shares: shares * before / close, entry_price: entry_price * close / before,
                        entry_usd_price: entry_usd_price && (entry_usd_price * close / before),
                        restated_from: restated_from && close)
    end

    # The entry price becomes an average, which is the close of no day: restated_from keeps that of entry_priced_on.
    def add(more, price:, usd_price:, priced_on:)
      total = shares + more
      assign_attributes(shares: total, entry_price: ((entry_price * shares) + (price * more)) / total,
                        entry_usd_price: ((entry_usd_price * shares) + (usd_price * more)) / total,
                        entry_priced_on: priced_on, restated_from: price)
    end

    # What is left keeps its entry price.
    def take(sold, price:, on:)
      return assign_attributes(status: "closed", exit_price: price, exit_date: on) if sold == shares

      self.shares -= sold
    end
  end
end
