# frozen_string_literal: true

module Investments
  class PortfolioCalculatorService
    include Callable

    def initialize(holdings:, display_currency: nil, rates: {})
      @holdings = holdings
      @display_currency = display_currency
      @rates = rates
    end

    def call
      {
        total_invested: total_invested,
        current_value: current_value,
        gain_loss: gain_loss,
        gain_loss_percent: gain_loss_percent,
        holdings_count: @holdings.size,
        allocation_by_category: allocation_by_category,
        allocation_chart_data: allocation_chart_data
      }
    end

    private

    def total_invested
      @total_invested ||= @holdings.sum { |h| h.total_cost * rate_for(h.currency) }
    end

    def current_value
      @current_value ||= @holdings.sum { |h| (h.current_value || h.total_cost) * rate_for(h.currency) }
    end

    def gain_loss
      current_value - total_invested
    end

    def gain_loss_percent
      return 0 if total_invested.zero?

      (gain_loss / total_invested) * 100
    end

    def allocation_by_category
      @holdings.each_with_object(Hash.new(0)) do |holding, acc|
        category = holding.asset.category
        acc[category] += (holding.current_value || holding.total_cost) * rate_for(holding.currency)
      end
    end

    def rate_for(currency)
      @rates.fetch(currency, 1.0)
    end

    def allocation_chart_data
      alloc = allocation_by_category
      total = alloc.values.sum
      return { labels: [], datasets: [{ data: [], backgroundColor: [] }] } if total.zero?

      labels = []
      data = []
      colors = []

      alloc.each do |category, value|
        labels << category
        data << (value / total * 100).round(2)
        colors << CategoryColors.for(category)
      end

      { labels: labels, datasets: [{ data: data, backgroundColor: colors }] }
    end
  end
end
