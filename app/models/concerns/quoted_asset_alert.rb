# frozen_string_literal: true

# What both kinds of alerts share. One on a symbol that is no longer quoted would wait forever.
module QuotedAssetAlert
  extend ActiveSupport::Concern

  included do
    scope :active, -> { where(active: true) }
    scope :able_to_go_off, -> { active.where(asset: Asset.still_quoted) }
    scope :paused_by_plan, -> { where(paused_by_plan: true) }
  end

  # Skips validations: a condition that is no longer accepted must not keep an alert on.
  def pause(by_plan: false) = update_columns(active: false, paused_by_plan: by_plan, updated_at: Time.current)

  private

  def asset_still_quoted
    errors.add(:base, :no_longer_quoted, symbol: asset.symbol) if asset&.retired?
  end
end
