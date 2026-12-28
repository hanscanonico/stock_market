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

    # { asset id => Quotes::Quote }
    def quotes(assets, on:) = Quotes.new(market: self, on: on).for(assets)

    def execution_prices(asset_ids, on:)
      ExecutionPricesService.call(asset_ids: asset_ids, on: on)
    end

    # { position => the highest close since it was bought }
    def peaks(positions, on:)
      peaks = positions.index_with { |position| Peak.at_purchase(position) }
      bars = bars_since(peaks.values.map(&:on).min, positions.map(&:asset_id), on: on)
      peaks.to_h do |position, peak|
        since = bars.fetch(position.asset_id, []).drop_while { |bar| bar.date < peak.on }
        [position, peak.raised_by(since, position.asset).close]
      end
    end

    def usd_rates(currencies, on:)
      Currencies::ConverterService.rates_to("USD", currencies, on: on)
    end

    private

    def bars_since(from, asset_ids, on:)
      Assets::Value.where(asset_id: asset_ids, date: from..on).order(:date)
                   .select(:asset_id, :date, :close, :volume).group_by(&:asset_id)
    end
  end
end
