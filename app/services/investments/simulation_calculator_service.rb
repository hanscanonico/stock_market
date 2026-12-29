# frozen_string_literal: true

module Investments
  class SimulationCalculatorService
    include Callable
    include ChartDatasetHelper

    Purchase = Data.define(:date, :shares)
    MONTHS_APART = { monthly: 1, yearly: 12 }.freeze
    # Longer than any closure of an exchange: past it, the last close is that of an asset no longer quoted.
    LONGEST_CLOSURE = 10.days

    # +current_price+ values a simulation that runs up to today, in place of its last close. +bars+ are those up to
    # the end date, oldest first, from a caller that has them.
    def initialize(asset:, amount:, start_date:, end_date: nil, frequency: :monthly, current_price: nil, bars: nil,
                   with_waiting: false)
      @asset = asset
      @amount = amount.to_f
      @start_date = start_date
      @end_date = end_date || Date.current
      @frequency = frequency.to_sym
      @current_price = current_price
      @bars = bars
      @with_waiting = with_waiting
    end

    def call
      return nil unless valid?

      {
        **position.figures,
        position: position,
        start_date: purchases.first.date,
        end_date: @end_date,
        frequency: @frequency,
        investment_count: investment_count,
        waiting: (waiting if @with_waiting),
        chart_data: chart_data
      }
    end

    private

    def valid?
      @amount.positive? &&
        @start_date.present? &&
        @start_date <= @end_date &&
        purchases.any?
    end

    def total_invested
      @total_invested ||= @amount * investment_count
    end

    def investment_dates
      return to_enum(:investment_dates) unless block_given?
      return [only_date].compact.each { yield it } if @frequency == :once

      months = MONTHS_APART.fetch(@frequency)
      (periods_before_prices(months)..).each do |period|
        # From the start, not the previous date, so a day a short month clamped comes back.
        date = @start_date >> (period * months)
        break if date >= @end_date && period.positive?

        yield date
      end
    end

    # That of the close used: the day's, or the last one before it, or the next one when we have none so near.
    def only_date
      bar = bars.rfind { it.date.between?(@start_date - LONGEST_CLOSURE, @start_date) } ||
            bars.find { it.date > @start_date }
      bar&.date
    end

    # A start centuries before the first price would otherwise try every month in between.
    def periods_before_prices(months)
      first_bar = bars.first&.date || @start_date
      months_between = ((first_bar.year - @start_date.year) * 12) + first_bar.month - @start_date.month
      [months_between / months, 0].max
    end

    def investment_count
      @investment_count ||= purchases.size
    end

    def purchases
      @purchases ||= investment_dates.filter_map do |date|
        price = price_for_date(date)
        Purchase.new(date: date, shares: @amount / price) if price&.positive?
      end
    end

    def shares_held
      # Plain addition, not Array#sum: the chart adds the same floats in the same order.
      @shares_held ||= purchases.inject(0.0) { |held, purchase| held + purchase.shares }
    end

    def bars = @bars ||= @asset.asset_values.on_or_before(@end_date).chronological.bars
    def bars_by_date = @bars_by_date ||= bars.index_by(&:date)

    def price_for_date(date)
      return bars_by_date[date].close if bars_by_date[date]

      # Non-trading days (weekends/holidays) fall back to the last close before them.
      closest = bars.rfind { |bar| bar.date <= date }
      closest&.close
    end

    def final_price
      @final_price ||= @current_price || price_for_date(@end_date)
    end

    def position
      @position ||= Position.new(invested: total_invested, shares: shares_held, price: final_price)
    end

    # Nil for a single purchase, which is no plan.
    def waiting
      WaitingPlanService.call(bars: bars, dates: purchases.map(&:date), amount: @amount) if purchases.many?
    end

    def chart_data
      @chart_data ||= calculate_chart_data
    end

    def calculate_chart_data
      first_day = [@start_date, purchases.first.date].min
      drawn = bars.drop_while { |bar| bar.date < first_day }
      return { labels: [], datasets: [] } if drawn.empty?

      build_chart_structure(running_totals(drawn))
    end

    def running_totals(drawn)
      pending = purchases.dup
      invested = 0.0
      shares = 0.0
      points = drawn.map do |bar|
        settled = settle(pending, through: bar.equal?(drawn.last) ? @end_date : bar.date)
        invested += @amount * settled.size
        settled.each { |purchase| shares += purchase.shares }
        [bar.date.strftime("%Y-%m-%d"), invested.round(2), (shares * bar.close).round(2).to_f]
      end
      labels, cumulative_invested, portfolio_values = points.transpose

      { labels: labels, cumulative_invested: cumulative_invested, portfolio_values: portfolio_values }
    end

    # A purchase on a non-trading day shows on the next bar; the last bar takes any still pending.
    def settle(pending, through:)
      pending.shift(pending.take_while { |purchase| purchase.date <= through }.size)
    end

    def build_chart_structure(chart_data)
      { labels: chart_data[:labels],
        datasets: [invested_line(chart_data[:cumulative_invested]), value_line(chart_data[:portfolio_values])] }
    end

    def invested_line(data)
      label, name = %w[invested invested_end].map { |words| I18n.t("investment_simulations.chart.#{words}") }
      build_dataset(label: label, data: data, border_color: Charts::OptionsBuilderService::INK_MUTED)
        .merge(key: :cumulative_invested, name: name, **Charts::OptionsBuilderService::REFERENCE_LINE)
    end

    def value_line(data)
      name = @asset.common_name
      build_dataset(label: name, data: data, border_color: Charts::OptionsBuilderService::EMERALD)
        .merge(key: :portfolio_value, name: name, fill: gap)
    end

    # Between the two lines: what the money made, or lost.
    def gap
      { target: 0, above: tint(Charts::OptionsBuilderService::EMERALD),
        below: tint(Charts::OptionsBuilderService::TERRACOTTA) }
    end
  end
end
