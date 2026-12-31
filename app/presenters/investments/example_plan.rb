# frozen_string_literal: true

module Investments
  # What the simulation opens on, told on the home page.
  class ExamplePlan
    # Nil without the prices of several months.
    def self.build
      simulation = SimulationPage.build(params: ActionController::Parameters.new)
      new(simulation) if simulation.result&.dig(:waiting) && simulation.drawn?
    end

    def initialize(simulation)
      @simulation = simulation
    end

    delegate :amount, :asset, to: :@simulation

    def invested = result[:total_invested]
    def worth = result[:final_value]
    def worth_waiting = result[:waiting].worth(result[:final_price])
    def start = result[:start_date]

    def chart = @chart ||= Charts::Savings.new(months)

    private

    def result = @simulation.result

    # [[date, [worth, paid in]]] at the last close of each month, then at the current price.
    def months
      [*closes, *newest].slice_when { |(day, _), (next_day, _)| day.month != next_day.month }.map(&:last)
    end

    def closes
      days, (paid, worth) = result[:chart_data].then { |data| [data[:labels], data[:datasets].pluck(:data)] }
      days.map(&:to_date).zip(worth.zip(paid))
    end

    # Without a newer price, the last close again. Empty on the day of a split.
    def newest
      last = @simulation.chart_end
      last.empty? ? [] : [[last[:date].to_date, last[:amounts].values_at(:portfolio_value, :cumulative_invested)]]
    end
  end
end
