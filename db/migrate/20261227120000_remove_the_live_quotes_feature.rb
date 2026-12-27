# frozen_string_literal: true

class RemoveTheLiveQuotesFeature < ActiveRecord::Migration[8.1]
  FEATURE = :live_quotes

  def up
    Flipper.remove(FEATURE)
  end

  def down
    Flipper.enable(FEATURE)
  end
end
