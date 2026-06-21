# frozen_string_literal: true

module Arena
  module Strategies
    # Flight-to-real-assets bull: rides momentum, but only within commodities
    # (universe narrowed via the agent's +universe_category+ config). Same
    # trailing-return ranking as Momentum5d, applied to a hard-asset sleeve.
    class Goldbug < Momentum5d
    end
  end
end
