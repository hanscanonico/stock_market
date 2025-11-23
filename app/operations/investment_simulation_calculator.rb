# frozen_string_literal: true

class InvestmentSimulationCalculator
  def initialize(stock:, amount:, start_date:, end_date: nil, frequency: :monthly, comparison_stock: nil)
    @stock = stock
    @comparison_stock = comparison_stock
    @amount = amount.to_f
    @start_date = start_date.is_a?(String) ? Date.parse(start_date) : start_date
    @end_date = end_date || Date.current
    @end_date = @end_date.is_a?(String) ? Date.parse(@end_date) : @end_date
    @frequency = frequency.to_sym
  end

  def call
    return nil unless valid?

    result = {
      total_invested: total_invested,
      final_value: final_value,
      gain_loss: gain_loss,
      gain_loss_percent: gain_loss_percent,
      total_shares: total_shares,
      average_price: average_price,
      final_price: final_price,
      start_date: normalized_start_date,
      end_date: @end_date,
      frequency: @frequency,
      investment_count: investment_count,
      chart_data: chart_data
    }

    if @comparison_stock
      comparison_calc = InvestmentSimulationCalculator.new(
        stock: @comparison_stock,
        amount: @amount,
        start_date: @start_date,
        end_date: @end_date,
        frequency: @frequency
      )
      comparison_result = comparison_calc.call
      result[:comparison] = comparison_result if comparison_result
      result[:chart_data] = chart_data_with_comparison(comparison_result[:chart_data]) if comparison_result
    end

    result
  end

  private

  def valid?
    @stock.present? && @amount.positive? && normalized_start_date <= @end_date && stock_values_available?
  end

  def stock_values_available?
    @stock.stock_values.any? && (@comparison_stock.nil? || @comparison_stock.stock_values.any?)
  end

  def normalized_start_date
    @normalized_start_date ||= begin
      date = @start_date
      date = date.beginning_of_month if monthly?
      date = date.beginning_of_year if yearly?
      date.to_date
    end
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
      current = normalized_start_date

      while current <= @end_date
        count += 1
        current = monthly? ? current.next_month : current.next_year
      end

      count
    end
  end

  def total_shares
    @total_shares ||= calculate_total_shares
  end

  def calculate_total_shares
    shares = 0.0
    current_date = normalized_start_date

    while current_date <= @end_date
      price = price_for_date(current_date)
      next unless price&.positive?

      shares += @amount / price
      current_date = monthly? ? current_date.next_month : current_date.next_year
    end

    shares.round(6)
  end

  def price_for_date(date)
    # Find the closest stock value on or before this date
    stock_value = @stock.stock_values
                        .where(date: ..date)
                        .order(date: :desc)
                        .first

    stock_value&.close
  end

  def final_price
    @final_price ||= @stock.stock_values.latest.first&.close || 0.0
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
    labels = []
    cumulative_invested = []
    portfolio_values = []
    cumulative_invested_amount = 0.0
    accumulated_shares = 0.0

    # Get all stock values in the date range, ordered by date
    stock_values = @stock.stock_values
                         .where(date: normalized_start_date..@end_date)
                         .order(date: :asc)
                         .to_a

    return { labels: [], datasets: [] } if stock_values.empty?

    # Track investment dates with normalized dates for lookup
    investment_dates_map = {}
    current = normalized_start_date
    while current <= @end_date
      normalized = monthly? ? current.beginning_of_month : current.beginning_of_year
      investment_dates_map[normalized] = true
      current = monthly? ? current.next_month : current.next_year
    end

    # Iterate through stock values and calculate cumulative values
    stock_values.each do |stock_value|
      date = stock_value.date
      normalized_date = monthly? ? date.beginning_of_month : date.beginning_of_year
      labels << date.strftime("%Y-%m-%d")

      # If this is an investment date, add the investment
      if investment_dates_map[normalized_date]
        cumulative_invested_amount += @amount
        price = stock_value.close
        accumulated_shares += @amount / price if price.positive?
      end

      cumulative_invested << cumulative_invested_amount.round(2)
      portfolio_values << (accumulated_shares * stock_value.close).round(2)
    end

    {
      labels: labels,
      datasets: [
        {
          label: "Cumulative Invested",
          data: cumulative_invested,
          borderColor: "rgb(75, 192, 192)",
          backgroundColor: "rgba(75, 192, 192, 0.2)",
          tension: 0.1,
          fill: false
        },
        {
          label: "Portfolio Value",
          data: portfolio_values,
          borderColor: "rgb(46, 204, 113)",
          backgroundColor: "rgba(46, 204, 113, 0.2)",
          tension: 0.1,
          fill: false
        }
      ]
    }
  end

  def chart_data_with_comparison(comparison_chart_data)
    return chart_data unless comparison_chart_data && comparison_chart_data[:labels].any?

    # Align data by dates
    main_data = chart_data
    comparison_labels = comparison_chart_data[:labels]
    comparison_portfolio_values = comparison_chart_data[:datasets].find do |d|
      d[:label] == "Portfolio Value"
    end&.dig(:data) || []

    # Create a map of comparison data by date
    comparison_by_date = {}
    comparison_labels.each_with_index do |label, index|
      comparison_by_date[label] = comparison_portfolio_values[index] if comparison_portfolio_values[index]
    end

    # Align comparison data with main data dates
    aligned_comparison_data = main_data[:labels].map do |label|
      comparison_by_date[label]
    end

    # Add comparison dataset
    datasets = main_data[:datasets].dup
    datasets << {
      label: "#{@comparison_stock.name} Portfolio Value",
      data: aligned_comparison_data,
      borderColor: "rgb(255, 99, 132)",
      backgroundColor: "rgba(255, 99, 132, 0.2)",
      tension: 0.1,
      fill: false
    }

    {
      labels: main_data[:labels],
      datasets: datasets
    }
  end
end
