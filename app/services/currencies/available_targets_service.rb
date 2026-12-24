# frozen_string_literal: true

module Currencies
  class AvailableTargetsService
    # Each source is { currency:, asset_values: } over the chart range; a target must cover all of them.
    def self.with_coverage(sources:)
      reduce_sources(sources) do |source|
        asset_dates = source[:asset_values].map(&:date).sort
        pairs_by_target = Assets::ForeignExchange.pairs_by_counterpart(source[:currency])
        targets = ([source[:currency]] + pairs_by_target.keys).compact.uniq.sort
        next targets if asset_dates.empty?

        covering_ids = covering_pair_ids(pairs_by_target.values.map { |pair| pair.asset.id }, asset_dates)
        targets.select do |target|
          target == source[:currency] || covering_ids.include?(pairs_by_target[target].asset.id)
        end
      end
    end

    # A pair covers the dates when each has a rate on it or at most FORWARD_FILL_WINDOW days before it.
    def self.covering_pair_ids(pair_ids, dates)
      window = ConverterService::FORWARD_FILL_WINDOW
      earliest_rate_day = dates.first - window
      started = Assets::Value.where(asset_id: pair_ids, date: earliest_rate_day..dates.first).distinct.pluck(:asset_id)
      broken = holes(started, earliest_rate_day..dates.last).filter_map do |id, last_rate, next_rate|
        uncovered = dates.bsearch { |date| date > last_rate + window }
        id if uncovered && (next_rate.nil? || uncovered < next_rate)
      end
      started - broken
    end

    # Found in SQL: the pairs of one currency hold about 100,000 rates, with a handful of holes.
    def self.holes(pair_ids, range)
      rates = Assets::Value.where(asset_id: pair_ids, date: range)
                           .select(:asset_id, :date,
                                   "LEAD(date) OVER (PARTITION BY asset_id ORDER BY date) AS next_date")
      Assets::Value.from(rates, :asset_values)
                   .where("next_date IS NULL OR next_date - date > ?", ConverterService::FORWARD_FILL_WINDOW + 1)
                   .pluck(:asset_id, :date, :next_date)
    end

    def self.reduce_sources(sources, &)
      return [] if sources.empty?

      sets = sources.map(&)
      sets.reduce { |intersection, set| intersection & set }.sort
    end

    private_class_method :covering_pair_ids, :holes, :reduce_sources
  end
end
