# frozen_string_literal: true

class WatchlistItem < ApplicationRecord
  belongs_to :user
  belongs_to :asset, polymorphic: true

  validates :asset_type, inclusion: { in: -> { Assets::Base.asset_classes.map(&:name) } }
  validates :asset_id, uniqueness: { scope: [:user_id, :asset_type] }
end
