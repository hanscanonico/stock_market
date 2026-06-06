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

    # Is a (non-initial) rebalance due on +today+ for a round opened on +started_on+?
    # Cadence is proportional to the horizon; the initial allocation happens at open.
    def rebalance_due?(horizon, started_on, today)
      return false if today == started_on

      case horizon.to_s
      when "continuous", "week" then true                     # daily
      when "month" then ((today - started_on).to_i % 7).zero? # weekly
      when "year"  then today.day == 1                        # monthly
      else false                                              # day: one pick per round
      end
    end
  end
end
