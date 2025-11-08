# frozen_string_literal: true

class StockComparisonDataAligner
  def self.call(main_stock_values, comparison_stock_values)
    comparison_by_date = comparison_stock_values.index_by(&:date)
    main_stock_values.map do |main_value|
      date = main_value.date
      comparison_value = comparison_by_date[date]

      comparison_value&.close
    end
  end
end
