# frozen_string_literal: true

module Arena
  module Strategies
    # Pump chaser: rides short-window momentum within crypto only (universe
    # narrowed via the agent's +universe_category+ config). Same trailing-return
    # ranking as Momentum5d with a deliberately short default lookback.
    class CryptoDegen < Momentum5d
    end
  end
end
