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

    # The highest close since it was bought, kept as a ratio to the price paid: no split or dividend changes that.
    def peak_close
      (entry_price * (peak_ratio || 1)).round(4) # a close's own precision
    end

    def raise_peak(close)
      self.peak_ratio = close / entry_price if close > peak_close
    end

    # The same money at another entry price, as after a split: twice the shares at half the price. Not saved.
    def restate(close)
      ratio = entry_price / close
      assign_attributes(shares: shares * ratio, entry_price: close,
                        entry_usd_price: entry_usd_price && (entry_usd_price / ratio))
    end
  end
end
