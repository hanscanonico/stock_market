# frozen_string_literal: true

# An asset whose daily changes were close to those of another; see docs/adr/0034-instruments-that-move-alike.md.
class AssetPeer < ApplicationRecord
  belongs_to :asset
  belongs_to :peer, class_name: "Asset"

  validates :correlation, :since, presence: true
  validates :peer_id, uniqueness: { scope: :asset_id }

  scope :closest_first, -> { order(correlation: :desc, peer_id: :asc) }

  # A year can start on a day without a session, but not a week without one.
  def over_a_year? = since <= Assets::PeersRefreshService::PERIOD.before(created_at).to_date + 1.week
end
