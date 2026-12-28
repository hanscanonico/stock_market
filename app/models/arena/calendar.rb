# frozen_string_literal: true

module Arena
  # Windows are calendar blocks of whole weeks or months, shared by every agent of a horizon; non-trading days are
  # absorbed at valuation time by falling back to the last available close.
  module Calendar
    module_function

    Span = Data.define(:unit, :count)

    SPANS = {
      "week" => Span.new(:week, 1), "two_weeks" => Span.new(:week, 2), "three_weeks" => Span.new(:week, 3),
      "month" => Span.new(:month, 1), "two_months" => Span.new(:month, 2), "year" => Span.new(:month, 12)
    }.freeze
    # Multi-week blocks count from this Monday, so every two- and three-week agent shares one cohort calendar.
    WEEK_EPOCH = Date.new(2024, 1, 1)

    def window_for(horizon, date)
      return { started_on: date, ends_on: nil } if continuous?(horizon)

      span = span_for(horizon)
      started_on = block_start(span, date)
      { started_on: started_on, ends_on: block_after(span, started_on) - 1 }
    end

    # One horizon's length after +date+: a window shorter than this cannot settle a full round.
    def one_round_after(horizon, date)
      block_after(span_for(horizon), date)
    end

    def period_ended?(horizon, started_on, today)
      !continuous?(horizon) && new_block?(span_for(horizon), started_on, today)
    end

    def new_block?(span, since, today)
      block_start(span, today) > block_start(span, since)
    end

    # What a day does to an agent whose open round began on +started_on+ (nil: no round yet).
    def step(horizon, started_on, today)
      return :open if started_on.nil?
      return :roll if period_ended?(horizon, started_on, today)

      rebalance_due?(horizon, started_on, today) ? :rebalance : :mark
    end

    # Whether to actually trade is RebalanceService's call, via the hysteresis band.
    def rebalance_due?(_horizon, started_on, today)
      today != started_on
    end

    # Ranks beyond top_n a holding may slip before it is sold, so churn and fees shrink with horizon length.
    HYSTERESIS_BANDS = {
      "week" => 0, "two_weeks" => 1, "three_weeks" => 2, "month" => 3, "two_months" => 4, "year" => 5,
      "continuous" => 0
    }.freeze

    def hysteresis_band(horizon)
      HYSTERESIS_BANDS.fetch(horizon.to_s, 0)
    end

    def continuous?(horizon)
      horizon.to_s == "continuous"
    end

    def span_for(horizon)
      SPANS.fetch(horizon.to_s) { raise ArgumentError, "unknown horizon #{horizon}" }
    end

    def block_start(span, date)
      if span.unit == :week
        block_days = 7 * span.count
        WEEK_EPOCH + ((date.beginning_of_week - WEEK_EPOCH).to_i / block_days * block_days)
      else
        month_index = (date.month - 1) / span.count * span.count
        Date.new(date.year, month_index + 1, 1)
      end
    end

    # How many whole ones went by, such as the months from the 15th to the 15th. A month too short ends on its last day.
    def spans_between(span, from, to)
      return (to - from).to_i / (7 * span.count) if span.unit == :week

      months = ((to.year - from.year) * 12) + to.month - from.month
      (from >> months > to ? months - 1 : months) / span.count
    end

    def block_after(span, date)
      span.unit == :week ? date + (7 * span.count) : date >> span.count
    end
  end
end
