# frozen_string_literal: true

class SavedScreenerMatch < ApplicationRecord
  belongs_to :saved_screener
  belongs_to :asset

  validates :first_matched_on, :last_matched_on, presence: true
  validates :asset_id, uniqueness: { scope: :saved_screener_id }
end
