# frozen_string_literal: true

class RemoveTheArenaBacktestsFeature < ActiveRecord::Migration[8.1]
  FEATURE = :arena_backtests

  def up
    Flipper.remove(FEATURE)
  end

  def down
    Flipper.enable(FEATURE)
  end
end
