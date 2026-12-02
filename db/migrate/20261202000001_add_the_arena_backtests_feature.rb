# frozen_string_literal: true

class AddTheArenaBacktestsFeature < ActiveRecord::Migration[8.1]
  FEATURE = :arena_backtests

  def up
    Flipper.add(FEATURE) unless Flipper.exist?(FEATURE)
  end

  def down
    Flipper.remove(FEATURE)
  end
end
