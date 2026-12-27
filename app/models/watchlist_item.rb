# frozen_string_literal: true

class WatchlistItem < ApplicationRecord
  belongs_to :user
  belongs_to :asset

  validates :asset_id, uniqueness: { scope: :user_id }

  scope :with_move_emails, -> { joins(:user).where.not(users: { watchlist_move_percent: nil }) }

  # A row already there fails the validation; one inserted concurrently trips the unique index.
  def self.watch(asset)
    create_or_find_by!(asset: asset)
  rescue ActiveRecord::RecordInvalid
    find_by(asset: asset) || raise
  end

  # +moves+ as { asset_id:, price:, change:, at: }, each with its asset. None once the user has stopped the emails, nor
  # of an asset taken off the list since.
  def self.moves_to_tell(user, moves)
    return [] if user.watchlist_move_percent.nil?

    assets = user.watchlist_items.where(asset_id: moves.pluck(:asset_id)).includes(:asset).map(&:asset).index_by(&:id)
    moves.filter_map { |move| move.merge(asset: assets[move[:asset_id]]) if assets[move[:asset_id]] }
  end

  # Whether +live+, a LiveQuotes::InstrumentPrice, has a move to tell the user about. Rates move in points.
  def big_move?(live)
    return false if asset.rate? || !live.moving? || live.still_on_friday? || (moved_on && moved_on >= live.date)

    live.change.abs >= user.watchlist_move_percent
  end
end
