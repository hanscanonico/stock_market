# frozen_string_literal: true

# Unrelated to the provider-supplied `assets.description` column.
class AssetDescription < ApplicationRecord
  belongs_to :asset

  validates :locale, inclusion: { in: ->(_) { I18n.available_locales.map(&:to_s) } }
  validates :body, presence: true
  validates :asset_id, uniqueness: { scope: :locale }
end
