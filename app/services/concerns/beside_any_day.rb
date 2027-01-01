# frozen_string_literal: true

# What followed some cases over each horizon beside every close from the first case's, with the chance that random
# groups of as many ordinary days go as far (docs/adr/0045-what-happened-next.md). The includer gives +random+.
module BesideAnyDay
  # +chance+ tests the median change, +rise_chance+ the share higher: nil with fewer cases than asked for.
  Row = Data.define(:horizon, :sessions, :cases, :any, :chance, :rise_chance)

  RISE_SHARE = ->(changes) { changes.count(&:positive?) * 100.0 / changes.size }
  MEDIAN = Median.method(:of)

  private

  # +changes+ holds, for each case, one change per horizon of +horizons+ ({ name => sessions }), nil where the closes
  # don't reach that far yet.
  def rows_beside_any_day(changes, ordinary_closes, horizons, fewest:, draws: MarketEvents::Chance::DRAWS)
    horizons.each_with_index.map do |(horizon, sessions), index|
      known = changes.filter_map { it[index] }
      ordinary = changes_over(ordinary_closes, sessions)
      Row.new(horizon: horizon, sessions: sessions, cases: EventOutcome.of(known), any: EventOutcome.of(ordinary),
              chance: chance(known, ordinary, MEDIAN, fewest, draws),
              rise_chance: chance(known, ordinary, RISE_SHARE, fewest, draws))
    end
  end

  def chance(values, ordinary, measure, fewest, draws = MarketEvents::Chance::DRAWS)
    return if values.size < fewest

    MarketEvents::Chance.of(values, ordinary, random: random, measure: measure, draws: draws)
  end
end
