# frozen_string_literal: true

class InvestmentSimulationCalculator
  include ChartDatasetHelper

  def self.call(asset:, amount:, start_date:, end_date: nil, frequency: :monthly)
    new(asset:, amount:, start_date:, end_date:, frequency:).call
  end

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

    # Use count to avoid triggering abstract class table access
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

  def investment_count
    @investment_count ||= begin
      count = 0
      current = @start_date.to_date

      while current <= @end_date
        count += 1
        current = next_investment_date(current)
      end

      count
    end
  end

  def total_shares
    @total_shares ||= calculate_total_shares
  end

  def calculate_total_shares
    shares = 0.0
    current_date = @start_date.to_date

    while current_date <= @end_date
      price = price_for_date(current_date)
      shares += calculate_shares_for_price(price)
      current_date = next_investment_date(current_date)
    end

    shares.round(6)
  end

  # Preload stock values to avoid N+1 queries
  def asset_values_by_date
    @asset_values_by_date ||= @asset.asset_values
                                    .where(date: ..@end_date)
                                    .order(date: :asc)
                                    .index_by(&:date)
  end

  # Returns an array of all stock values sorted by date for fallback lookups
  def asset_values_sorted
    @asset_values_sorted ||= asset_values_by_date.values.sort_by(&:date)
  end

  def price_for_date(date)
    # First try exact date match from preloaded data

    return asset_values_by_date[date].close if asset_values_by_date[date]

    # Fall back to closest date before using binary search on sorted array
    closest = asset_values_sorted.reverse.find { |sv| sv.date <= date }
    closest&.close
  end

  def final_price
    @final_price ||= price_for_date(@end_date) || 0.0
  end

  def final_value
    @final_value ||= (total_shares * final_price).round(2)
  end

  def gain_loss
    @gain_loss ||= (final_value - total_invested).round(2)
  end

  def gain_loss_percent
    return 0.0 if total_invested.zero?

    @gain_loss_percent ||= ((gain_loss / total_invested) * 100).round(2)
  end

  def average_price
    return 0.0 if total_shares.zero?

    @average_price ||= (total_invested / total_shares).round(2)
  end

  def chart_data
    @chart_data ||= calculate_chart_data
  end

  def calculate_chart_data
    asset_values = load_asset_values_for_chart
    return { labels: [], datasets: [] } if asset_values.empty?

    investment_dates_map = build_investment_dates_map
    chart_data = process_asset_values(asset_values, investment_dates_map)

    build_chart_structure(chart_data)
  end

  def load_asset_values_for_chart
    @asset.asset_values
          .by_date_range_ordered(@start_date.to_date, @end_date)
          .to_a
  end

  def build_investment_dates_map
    investment_dates_map = {}
    current = @start_date.to_date

    while current <= @end_date
      investment_dates_map[current] = true
      current = next_investment_date(current)
    end

    investment_dates_map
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

  def process_asset_values(asset_values, investment_dates_map)
    labels = []
    cumulative_invested = []
    portfolio_values = []
    cumulative_invested_amount = 0.0
    accumulated_shares = 0.0

    asset_values.each do |stock_value|
      date = stock_value.date
      labels << date.strftime("%Y-%m-%d")

      if investment_dates_map[date]
        cumulative_invested_amount += @amount
        accumulated_shares += calculate_shares_for_price(stock_value.close)
      end

      cumulative_invested << cumulative_invested_amount.round(2)
      portfolio_values << (accumulated_shares * stock_value.close).round(2)
    end

    { labels: labels, cumulative_invested: cumulative_invested, portfolio_values: portfolio_values }
  end

  def calculate_shares_for_price(price)
    return 0.0 unless price&.positive?

    @amount / price
  end

  def build_chart_structure(chart_data)
    {
      labels: chart_data[:labels],
      datasets: [
        build_dataset(label: "Cumulative Invested", data: chart_data[:cumulative_invested],
                      border_color: "rgb(75, 192, 192)"),
        build_dataset(label: "Portfolio Value", data: chart_data[:portfolio_values],
                      border_color: "rgb(46, 204, 113)")
      ]
    }
  end
end
