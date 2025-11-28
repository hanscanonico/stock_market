# frozen_string_literal: true

class ChartDataBuilder
  def initialize(stock:, stock_values:, comparison_stock: nil, comparison_stock_values: nil)
    @stock = stock
    @stock_values = stock_values
    @comparison_stock = comparison_stock
    @comparison_stock_values = comparison_stock_values
  end

  def call
    if @comparison_stock && @comparison_stock_values.present?
      build_comparison_chart_data
    else
      build_single_stock_chart_data
    end
  end

  private

  def build_comparison_chart_data
    filtered_data = filter_to_common_dates
    labels = filtered_data[:dates].map { |date| date.strftime("%Y-%m-%d") }
    datasets = [
      build_dataset(label: @stock.name, data: filtered_data[:main_prices], type: :main),
      build_dataset(label: @comparison_stock.name, data: filtered_data[:comparison_prices], type: :comparison)
    ]

    { labels: labels, datasets: datasets }
  end

  def build_single_stock_chart_data
    labels = @stock_values.map { |v| v.date.strftime("%Y-%m-%d") }
    datasets = [
      build_dataset(label: @stock.name, data: @stock_values.map(&:close), type: :main)
    ]

    { labels: labels, datasets: datasets }
  end

  def build_dataset(label:, data:, type: :main)
    colors = ChartOptionsBuilder.dataset_colors(type)
    {
      label: label,
      data: data,
      borderColor: colors[:border],
      backgroundColor: colors[:background],
      tension: 0.1,
      fill: false
    }
  end

  def filter_to_common_dates
    main_by_date = @stock_values.index_by(&:date)
    comparison_by_date = @comparison_stock_values.index_by(&:date)

    common_dates = main_by_date.keys & comparison_by_date.keys
    common_dates = common_dates.sort

    {
      dates: common_dates,
      main_prices: common_dates.map { |date| main_by_date[date].close },
      comparison_prices: common_dates.map { |date| comparison_by_date[date].close }
    }
  end
end
