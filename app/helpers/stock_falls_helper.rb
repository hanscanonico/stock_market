# frozen_string_literal: true

module StockFallsHelper
  def rise_counts(rises)
    rises.transform_values { |rise| t("holding_periods.losses", count: rise.count, total: rise.total) }
  end

  def correlation_figure(value)
    article_number(value&.round(2)&.+(0.0)).sub("-", "−")
  end
end
