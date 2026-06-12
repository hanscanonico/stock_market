# frozen_string_literal: true

module Currencies
  class AvailableTargetsService
    # For the asset chart. Each source is { currency:, asset_values: } where
    # asset_values is the AssetValue relation/array covering the chart range.
    # Returns a sorted Array<String> of currencies that fully cover ALL sources.
    def self.with_coverage(sources:)
      reduce_sources(sources) do |source|
        asset_dates = source[:asset_values].map(&:date)
        pairs_by_target = fx_pairs_for(source[:currency])
        targets = ([source[:currency]] + pairs_by_target.keys).compact.uniq.sort
        next targets if asset_dates.empty?

        window = ConverterService::FORWARD_FILL_WINDOW
        fx_dates_by_asset_id = fx_dates_for(pairs_by_target.values, asset_dates.min - window, asset_dates.max)
        targets.select do |target|
          target == source[:currency] ||
            covers?(
              asset_dates: asset_dates,
              fx_dates: fx_dates_by_asset_id[pairs_by_target[target].asset.id] || [],
              window: window
            )
        end
      end
    end

    # For the portfolio. Sources are bare currency code strings.
    # Returns a sorted Array<String> where a spot rate exists from ALL source currencies.
    def self.spot(currencies:)
      reduce_sources(currencies) do |currency|
        candidates_for(currency).select do |target|
          target == currency || ConverterService.spot_rate(from: currency, to: target).present?
        end
      end
    end

    def self.candidates_for(currency)
      via_quote = Assets::ForeignExchange.where(quote_currency: currency).pluck(:base_currency)
      via_base  = Assets::ForeignExchange.where(base_currency: currency).pluck(:quote_currency)
      ([currency] + via_quote + via_base).uniq.compact.sort
    end

    # One query for every FX pair touching the currency, keyed by the other
    # currency of the pair. Pairs quoted in the source currency win over
    # pairs based in it, matching ConverterService#find_fx_pair preference.
    def self.fx_pairs_for(currency)
      pairs = Assets::ForeignExchange
              .eager_load(:asset)
              .where(base_currency: currency)
              .or(Assets::ForeignExchange.eager_load(:asset).where(quote_currency: currency))
      by_target = {}
      pairs.each do |pair|
        by_target[pair.base_currency] = pair if pair.quote_currency == currency
        by_target[pair.quote_currency] ||= pair if pair.base_currency == currency
      end
      by_target.except(currency)
    end

    def self.fx_dates_for(pairs, min_date, max_date)
      Assets::Value.where(asset_id: pairs.map { |p| p.asset.id }, date: min_date..max_date)
                   .order(:date)
                   .pluck(:asset_id, :date)
                   .each_with_object({}) { |(asset_id, date), h| (h[asset_id] ||= []) << date }
    end

    def self.covers?(asset_dates:, fx_dates:, window:)
      asset_dates.all? do |asset_date|
        lower = asset_date - window
        found = fx_dates.bsearch { |d| d >= lower }
        found && found <= asset_date
      end
    end

    def self.reduce_sources(sources, &)
      return [] if sources.empty?

      sets = sources.map(&)
      sets.reduce { |intersection, set| intersection & set }.sort
    end

    private_class_method :candidates_for, :fx_pairs_for, :fx_dates_for, :covers?, :reduce_sources
  end
end
