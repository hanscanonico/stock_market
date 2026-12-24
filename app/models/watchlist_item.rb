# frozen_string_literal: true

class WatchlistItem < ApplicationRecord
  belongs_to :user
  belongs_to :asset

  validates :asset_id, uniqueness: { scope: :user_id }

  scope :with_move_emails, -> { joins(:user).where.not(users: { watchlist_move_percent: nil }) }

  # Whether +live+, a LiveQuotes::InstrumentPrice, has a move to tell the user about. Rates move in points.
  def big_move?(live)
    return false if asset.rate? || !live.moving? || (moved_on && moved_on >= live.date)

    live.change.abs >= user.watchlist_move_percent
  end
end
