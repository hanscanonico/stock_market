# frozen_string_literal: true

module Investments
  class SimulationCalculatorService
    include Callable
    include ChartDatasetHelper

    Purchase = Data.define(:date, :shares)

    def initialize(asset:, amount:, start_date:, end_date: nil, frequency: :monthly)
      @asset = asset
      @amount = amount.to_f
      @start_date = start_date.is_a?(String) ? Date.parse(start_date) : start_date
      @end_date = end_date || Date.current
      @end_date = @end_date.is_a?(String) ? Date.parse(@end_date) : @end_date
      @frequency = frequency.to_sym
    end

    def call
      return nil unless valid?

      {
        total_invested: total_invested,
        final_value: final_value,
        gain_loss: gain_loss,
        gain_loss_percent: gain_loss_percent,
        total_shares: total_shares,
        average_price: average_price,
        final_price: final_price,
        start_date: @start_date.to_date,
        end_date: @end_date,
        frequency: @frequency,
        investment_count: investment_count,
        chart_data: chart_data
      }
    end

    private

    def valid?
      @asset.present? &&
        @amount.positive? &&
        @start_date.present? &&
        @start_date.to_date <= @end_date &&
        asset_values_available?
    end

    def asset_values_available?
      return false unless @asset

      # Read the counter cache rather than the association: Assets::Value is
      # abstract and querying it directly hits no table.
      @asset.asset_values_count.to_i.positive?
    end

    def monthly?
      @frequency == :monthly
    end

    def yearly?
      @frequency == :yearly
    end

    def total_invested
      @total_invested ||= @amount * investment_count
    end

    def investment_dates
      return to_enum(:investment_dates) unless block_given?

      current = @start_date.to_date
      loop do
        yield current
        current = next_investment_date(current)
        break if current >= @end_date
      end
    end

    def investment_count
      @investment_count ||= purchases.size
    end

    def purchases
      @purchases ||= investment_dates.map do |date|
        Purchase.new(date: date, shares: calculate_shares_for_price(price_for_date(date)))
      end
    end

    def shares_held
      # Plain addition, not Array#sum: the chart adds the same floats in the same order.
      @shares_held ||= purchases.inject(0.0) { |held, purchase| held + purchase.shares }
    end

    def total_shares
      @total_shares ||= shares_held.round(6)
    end

    def asset_values_by_date
      @asset_values_by_date ||= @asset.asset_values
                                      .on_or_before(@end_date)
                                      .chronological
                                      .index_by(&:date)
    end

    def asset_values_sorted
      @asset_values_sorted ||= asset_values_by_date.values.sort_by(&:date)
    end

    def price_for_date(date)
      return asset_values_by_date[date].close if asset_values_by_date[date]

      # Non-trading days (weekends/holidays) fall back to the last close before them.
      closest = asset_values_sorted.reverse.find { |sv| sv.date <= date }
      closest&.close
    end

    def final_price
      @final_price ||= price_for_date(@end_date) || 0.0
    end

    def final_value
      @final_value ||= (shares_held * final_price).round(2)
    end

    def gain_loss
      @gain_loss ||= (final_value - total_invested).round(2)
    end

    def gain_loss_percent
      return 0.0 if total_invested.zero?

      @gain_loss_percent ||= ((gain_loss / total_invested) * 100).round(2)
    end

    def average_price
      return 0.0 if shares_held.zero?

      @average_price ||= (total_invested / shares_held).round(2)
    end

    def chart_data
      @chart_data ||= calculate_chart_data
    end

    def calculate_chart_data
      asset_values = load_asset_values_for_chart
      return { labels: [], datasets: [] } if asset_values.empty?

      build_chart_structure(process_asset_values(asset_values))
    end

    def load_asset_values_for_chart
      @asset.asset_values
            .by_date_range(@start_date.to_date, @end_date)
            .to_a
    end

    def next_investment_date(date)
      if monthly?
        next_month_same_day(date)
      else
        next_year_same_day(date)
      end
    end

    def next_month_same_day(date)
      next_date = date.next_month
      # If the day doesn't exist in next month (e.g., Jan 31 -> Feb 31), use last day of month
      if next_date.day != date.day && date.day > 28
        next_date.end_of_month
      else
        next_date
      end
    end

    def next_year_same_day(date)
      next_date = date.next_year
      # Handle leap year edge case (Feb 29 -> Feb 28 in non-leap year)
      if date.month == 2 && date.day == 29 && !Date.leap?(next_date.year)
        Date.new(next_date.year, 2, 28)
      else
        next_date
      end
    end

    def process_asset_values(asset_values)
      pending = purchases.dup
      invested = 0.0
      shares = 0.0
      points = asset_values.map do |bar|
        settled = settle(pending, through: bar.equal?(asset_values.last) ? @end_date : bar.date)
        invested += @amount * settled.size
        settled.each { |purchase| shares += purchase.shares }
        [bar.date.strftime("%Y-%m-%d"), invested.round(2), (shares * bar.close).round(2)]
      end
      labels, cumulative_invested, portfolio_values = points.transpose

      { labels: labels, cumulative_invested: cumulative_invested, portfolio_values: portfolio_values }
    end

    # A purchase on a non-trading day shows on the next bar; the last bar takes any still pending.
    def settle(pending, through:)
      pending.shift(pending.take_while { |purchase| purchase.date <= through }.size)
    end

    def calculate_shares_for_price(price)
      return 0.0 unless price&.positive?

      @amount / price
    end

    def build_chart_structure(chart_data)
      {
        labels: chart_data[:labels],
        datasets: [
          build_dataset(label: series_label(:cumulative_invested), data: chart_data[:cumulative_invested],
                        border_color: "rgb(75, 192, 192)"),
          build_dataset(label: series_label(:portfolio_value), data: chart_data[:portfolio_values],
                        border_color: "rgb(46, 204, 113)")
        ]
      }
    end

    def series_label(key)
      I18n.t(key, scope: "investment_simulations.chart")
    end
  end
end
