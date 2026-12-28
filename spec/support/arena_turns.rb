# frozen_string_literal: true

module ArenaTurns
  # What ends each turn of a live round, the first one included: without it, the round has no standing.
  def value_round(round, on: Asset.newest_price_date)
    Arena::SnapshotService.call(round: round, on: on)
  end

  # As the daily job does, for one agent.
  def run_days(agent, *days) = days.each { |day| Arena::DailyJob.new.send(:advance, agent.reload, day) }

  # { symbol => percent of the round's whole value }, at the closes of that day.
  def shares_of_the_whole(round, on:)
    marks = Arena::Valuation.new(market: Arena::StoredMarket.new, on: on).marks(Arena::HoldingsService.call(round: round))
    whole = Arena::Valuation.sum(marks, cash: round.cash_balance)
    marks.to_h { |mark| [mark.position.asset.symbol, (mark.usd_value * 100 / whole).round(1)] }
  end
end

RSpec.configure { |config| config.include ArenaTurns }
