# frozen_string_literal: true

module Arena
  # The live engine's market: every read goes to the stored bars. Arena::Replay::Market is the in-memory twin.
  class StoredMarket
    def universe(agent, on:)
      UniverseService.call(agent: agent, as_of: on)
    end

    def windows(assets, on:, rows:)
      RecentWindowService.call(assets: assets, as_of: on, rows: rows)
    end

    # { [condition, asset] => :holds | :does_not_hold | :cant_tell }
    def signals(assets, conditions, on:)
      Indicators::ConditionEvaluationService.answers(conditions.product(assets), as_of: on).transform_values(&:state)
    end

    def execution_prices(asset_ids, on:)
      ExecutionPricesService.call(asset_ids: asset_ids, on: on)
    end

    def usd_rates(currencies, on:)
      Currencies::ConverterService.rates_to("USD", currencies, on: on)
    end
  end
end
