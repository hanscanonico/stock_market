# frozen_string_literal: true

# The switch that takes live prices off every page without a deploy (ADR 0026), at /admin/flipper.
class AddTheLiveQuotesFeature < ActiveRecord::Migration[8.1]
  FEATURE = :live_quotes

  def up
    Flipper.enable(FEATURE) unless Flipper.exist?(FEATURE)
  end

  def down
    Flipper.remove(FEATURE)
  end
end
