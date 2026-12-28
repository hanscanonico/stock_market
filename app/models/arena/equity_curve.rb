# frozen_string_literal: true

module Arena
  # What one stake became, rolled from round to round: each round's daily value times the settled rounds'
  # growth before it. On a roll day the new round's opening value wins.
  module EquityCurve
    Leg = Data.define(:starting_cash, :final_value, :snapshots) do
      def settled? = !final_value.nil?
    end

    module_function

    def chain(legs)
      growth = 1.to_d
      legs.each_with_object({}) do |leg, points|
        leg.snapshots.each { |date, value| points[date] = growth * value }
        growth *= leg.final_value / leg.starting_cash if leg.settled?
      end.to_a
    end

    # { agent_id => [[date, value], ...] } over the agents' stored rounds, in a fixed number of queries.
    def by_agent(agent_ids, since: nil)
      rounds = Round.where(arena_agent_id: agent_ids).order(:started_on, :id)
                    .pluck(:arena_agent_id, :id, :starting_cash, :final_value)
      snapshots = Snapshot.where(arena_round_id: rounds.map(&:second)).where(date: since..).order(:date)
                          .pluck(:arena_round_id, :date, :total_value).group_by(&:first)

      rounds.group_by(&:first).transform_values do |agent_rounds|
        chain(agent_rounds.map do |_, id, starting_cash, final_value|
          Leg.new(starting_cash: starting_cash, final_value: final_value,
                  snapshots: snapshots.fetch(id, []).map { |_, date, value| [date, value] })
        end)
      end
    end

    # Compounded, and only over at least a year: annualising a shorter run invents a result.
    # The days may be ISO 8601 text, as a stored test has them.
    def annual_return_pct(points, stake: Backtest::STAKE)
      return if points.size < 2

      days = (points.last.first.to_date - points.first.first.to_date).to_i
      return if days < 365 || !points.last.last.positive?

      # In floats: raising a decimal to such a power is slow, and the Arena's pages do it hundreds of times.
      ((((points.last.last.to_f / stake)**(365.25 / days)) - 1) * 100).round(2)
    end

    # { year => return }, each year measured from the last value of the year before.
    def yearly_returns(points, stake: Backtest::STAKE)
      base = stake
      points.to_h { |date, value| [date.to_s.first(4).to_i, value] }.transform_values do |closing|
        Backtest.return_pct(closing, base).tap { base = closing }
      end
    end

    def month_end_values(points) = points.to_h { |date, value| [date.to_s.first(7), value] }.values

    # The deepest fall from a previous high, as a negative percentage; nil without two points.
    def max_drawdown_pct(points)
      return if points.size < 2

      peak = points.first.last
      points.map do |_, value|
        peak = [peak, value].max
        (value - peak) / peak * 100
      end.min.to_f.round(2)
    end
  end
end
