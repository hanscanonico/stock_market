# frozen_string_literal: true

module Arena
  # Shared contest calendar: every agent in a horizon uses identical round
  # windows (1d = trading day, 1w = ISO week, 1m = calendar month, 1y = year).
  # Trading-day gaps (weekends/holidays) are absorbed at valuation time by
  # falling back to the last available close, so windows are defined by calendar.
  module Calendar
    module_function

    def window_for(horizon, date)
      case horizon.to_s
      when "continuous" then { started_on: date, ends_on: nil } # rolling, never settles
      when "day"   then { started_on: date, ends_on: date }
      when "week"  then { started_on: date.beginning_of_week, ends_on: date.end_of_week }
      when "month" then { started_on: date.beginning_of_month, ends_on: date.end_of_month }
      when "year"  then { started_on: date.beginning_of_year, ends_on: date.end_of_year }
      else raise ArgumentError, "unknown horizon #{horizon}"
      end
    end

    # Has the window of a round opened on +started_on+ ended by +today+?
    def period_ended?(horizon, started_on, today)
      case horizon.to_s
      when "continuous" then false # never settles
      when "day"   then today > started_on
      when "week"  then today.beginning_of_week > started_on.beginning_of_week
      when "month" then today.beginning_of_month > started_on.beginning_of_month
      when "year"  then today.beginning_of_year > started_on.beginning_of_year
      else raise ArgumentError, "unknown horizon #{horizon}"
      end
    end

    # Should the book be re-evaluated on +today+ for a round opened on +started_on+?
    # Every horizon evaluates daily after the open (except :day, whose round settles
    # the next day before any in-round rebalance applies). The actual trade/no-trade
    # decision lives in RebalanceService via the horizon-scaled hysteresis band below.
    def rebalance_due?(horizon, started_on, today)
      return false if today == started_on

      horizon.to_s != "day"
    end

    # Extra ranks beyond top_n a held position may slip to before it is sold. A
    # wider band makes the agent more reluctant to trade, so churn (and fees) scale
    # down with horizon length rather than by an arbitrary calendar cadence. Tunable.
    # ":day" is intentionally absent — its round never rebalances, so the band is
    # never consulted and the fetch default (0) is moot.
    HYSTERESIS_BANDS = { "week" => 0, "month" => 3, "year" => 5, "continuous" => 0 }.freeze

    def hysteresis_band(horizon)
      HYSTERESIS_BANDS.fetch(horizon.to_s, 0)
    end
  end
end
