# frozen_string_literal: true

# Starts the Ruby Yahoo client on a fifth of the symbols (ADR 0010); /admin/flipper changes the share from there.
class RollOutTheRubyYahooClient < ActiveRecord::Migration[8.1]
  FEATURE = :yahoo_ruby_client

  def up
    return if Flipper.exist?(FEATURE)

    Flipper.add(FEATURE)
    Flipper.enable_percentage_of_actors(FEATURE, 20)
  end

  def down
    Flipper.remove(FEATURE)
  end
end
