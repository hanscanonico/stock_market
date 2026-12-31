# frozen_string_literal: true

module Assistant
  class SimulateInvestment < Tool
    include Dates

    tool_name "simulate_investment"
    title "What an investment would be worth"
    description "What money put in one asset on a past date would be worth today, or on a later date: invested once, " \
                "or the same amount each month or year. Next to a second asset if asked. The amount is in the " \
                "currency of each asset. Dividends of stocks and ETFs count as reinvested. Fees and taxes are left " \
                "out. For a plan in one asset, also says if waiting for a dip before each purchase would have paid."
    takes({ symbol: SYMBOL, amount: { type: "number", exclusiveMinimum: 0, description: "Invested each time" },
            frequency: { type: "string", enum: Investments::SimulationPage::FREQUENCIES },
            from: { **DATE, description: "Of the first purchase. Ten years before the end unless given" },
            to: { **DATE, description: "Today unless given. A plan in an asset no longer quoted ends at its " \
                                       "last close" },
            compare_with: SYMBOL }, required: %w[symbol amount frequency])
    annotations(**READS)

    def answer(symbol:, amount:, frequency:, from: nil, to: nil, compare_with: nil)
      asked = { asset_symbol: asset_named(symbol).symbol, amount: amount, frequency: frequency,
                comparison_asset_symbol: (asset_named(compare_with).symbol if compare_with),
                start_date: (date(from).iso8601 if from), end_date: (date(to).iso8601 if to) }
      simulation = Investments::SimulationPage.build(params: ActionController::Parameters.new(asked.compact))
      raise Refusal, helpers.simulation_error(simulation) if simulation.error

      { amount: amount, frequency: simulation.frequency, from: simulation.start_date, to: simulation.end_date,
        results: simulation.ranked_sides.map { |side| row(side, simulation.end_date) },
        note: notes_on(simulation).join(" ").presence }.compact
    end

    private

    # In the words of the page.
    def notes_on(simulation)
      waiting = helpers.simulation_waiting(simulation)
      basis = I18n.t("investment_simulations.waiting.basis") if waiting
      [without_second(simulation), waiting, basis, *helpers.simulation_notes(simulation)].compact
    end

    def without_second(simulation)
      return I18n.t("investment_simulations.notes.second_refused") if simulation.second_refused?

      name = simulation.left_out&.common_name
      I18n.t("investment_simulations.notes.left_out", name: name) if name
    end

    def row(side, last_day)
      result = side.result
      AssetFacts.identity(side.asset).merge(
        first_purchase: result[:start_date], purchases: result[:investment_count],
        total_invested: rounded(result[:total_invested]), final_value: rounded(result[:final_value]),
        gain_percent: rounded(result[:gain_loss_percent]),
        average_price_paid: AssetFacts.figure(result[:average_price]), price: AssetFacts.figure(result[:final_price]),
        as_of: side.live&.quoted? ? side.live.local_time.iso8601 : last_close_date(side.asset, last_day)
      )
    end

    def last_close_date(asset, last_day) = asset.asset_values.on_or_before(last_day).maximum(:date)
  end
end
