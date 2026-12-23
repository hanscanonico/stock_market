# frozen_string_literal: true

module ArenaTurns
  # What ends each turn of a live round, the first one included: without it, the round has no standing.
  def value_round(round, on: Asset.newest_price_date)
    Arena::SnapshotService.call(round: round, on: on)
  end
end

RSpec.configure { |config| config.include ArenaTurns }
