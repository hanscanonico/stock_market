# frozen_string_literal: true

module Contests
  # "Pick for me": five of the US stocks the Arena's strategies pick from, drawn anew each time.
  module RandomPicks
    def self.draw
      Universe.pickable.by_type(:stock).where.not(symbol: Asset.symbols_traded_by_name_only)
              .pluck(:id).sample(ContestPlayer::PICKS, random: Random.new)
    end
  end
end
