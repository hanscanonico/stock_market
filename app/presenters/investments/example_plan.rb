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

    # [[date, [worth, paid in]]] at the last close of each month.
    def months
      days, (paid, worth) = result[:chart_data].then { |data| [data[:labels], data[:datasets].pluck(:data)] }
      days.map(&:to_date).zip(worth.zip(paid)).slice_when { |(day, _), (next_day, _)| day.month != next_day.month }
          .map(&:last)
    end
  end
end
