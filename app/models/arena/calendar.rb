# frozen_string_literal: true

module Arena
  # Windows are calendar-based (ISO week, calendar month, year); non-trading days are absorbed at
  # valuation time by falling back to the last available close.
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

    # One horizon's length after +date+: a window shorter than this cannot settle a full round.
    def one_round_after(horizon, date)
      case horizon.to_s
      when "day"   then date + 1
      when "week"  then date + 7
      when "month" then date >> 1
      when "year"  then date >> 12
      else raise ArgumentError, "no round length for horizon #{horizon}"
      end
    end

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

    # What a day does to an agent whose open round began on +started_on+ (nil: no round yet).
    def step(horizon, started_on, today)
      return :open if started_on.nil?
      return :roll if period_ended?(horizon, started_on, today)

      rebalance_due?(horizon, started_on, today) ? :rebalance : :mark
    end

    # :day never rebalances (it settles first); whether to actually trade is RebalanceService's call,
    # via the hysteresis band.
    def rebalance_due?(horizon, started_on, today)
      return false if today == started_on

      horizon.to_s != "day"
    end

    # Ranks beyond top_n a holding may slip before it is sold, so churn and fees shrink with horizon length.
    # "day" is absent on purpose: its round never rebalances.
    HYSTERESIS_BANDS = { "week" => 0, "month" => 3, "year" => 5, "continuous" => 0 }.freeze

    def hysteresis_band(horizon)
      HYSTERESIS_BANDS.fetch(horizon.to_s, 0)
    end
  end
end
