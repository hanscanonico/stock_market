# frozen_string_literal: true

module Currencies
  class AvailableTargetsService
    # For the asset chart. Each source is { currency:, asset_values: } where
    # asset_values is the AssetValue relation/array covering the chart range.
    # Returns a sorted Array<String> of currencies that fully cover ALL sources.
    def self.with_coverage(sources:)
      reduce_sources(sources) do |source|
        asset_dates = source[:asset_values].map(&:date)
        candidates_for(source[:currency]).select do |target|
          target == source[:currency] ||
            fully_covers?(
              from: source[:currency], to: target,
              asset_dates: asset_dates,
              window: ConverterService::FORWARD_FILL_WINDOW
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

    def self.fully_covers?(from:, to:, asset_dates:, window:)
      return true if asset_dates.empty?

      pair = find_fx_pair(from, to)
      return false unless pair

      min_date = asset_dates.min - window
      max_date = asset_dates.max
      fx_dates = pair.asset_values.where(date: min_date..max_date).pluck(:date).sort

      asset_dates.all? do |asset_date|
        lower = asset_date - window
        found = fx_dates.bsearch { |d| d >= lower }
        found && found <= asset_date
      end
    end

    def self.find_fx_pair(from, to)
      Assets::ForeignExchange.eager_load(:asset).find_by(base_currency: to, quote_currency: from) ||
        Assets::ForeignExchange.eager_load(:asset).find_by(base_currency: from, quote_currency: to)
    end

    def self.reduce_sources(sources, &)
      return [] if sources.empty?

      sets = sources.map(&)
      sets.reduce { |intersection, set| intersection & set }.sort
    end

    private_class_method :candidates_for, :fully_covers?, :find_fx_pair, :reduce_sources
  end
end
