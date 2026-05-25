# frozen_string_literal: true

module Currencies
  class ConverterService
    include Callable

    ConvertedValue = Struct.new(:date, :open, :high, :low, :close, :volume, keyword_init: true)

    def initialize(asset_values:, source_currency:, target_currency:, start_date:, end_date:)
      @asset_values    = asset_values
      @source_currency = source_currency.to_s.upcase
      @target_currency = target_currency.to_s.upcase
      @start_date      = start_date
      @end_date        = end_date
    end

    def call
      return @asset_values if @source_currency == @target_currency

      fx_rates = load_fx_rates
      return @asset_values if fx_rates.empty?

      convert_values(fx_rates)
    end

    def self.spot_rate(from:, to:)
      return 1.0 if from == to

      pair = Assets::ForeignExchange.find_by(base_currency: from, quote_currency: to)
      return pair.current_price.to_f if pair&.current_price&.positive?

      pair = Assets::ForeignExchange.find_by(base_currency: to, quote_currency: from)
      return 1.0 / pair.current_price.to_f if pair&.current_price&.positive?

      Rails.logger.warn("Currencies::ConverterService.spot_rate: no FX rate for #{from}->#{to}")
      nil
    end

    def self.rates_to(target_currency, from_currencies)
      from_currencies.index_with do |currency|
        spot_rate(from: currency, to: target_currency)
      end
    end

    def self.available_target_currencies(from_currency)
      via_quote = Assets::ForeignExchange.where(quote_currency: from_currency).pluck(:base_currency)
      via_base  = Assets::ForeignExchange.where(base_currency: from_currency).pluck(:quote_currency)
      ([from_currency] + via_quote + via_base).uniq.compact.sort
    end

    def self.available_common_currencies(currency_a, currency_b)
      currencies_a = available_target_currencies(currency_a)
      currencies_b = available_target_currencies(currency_b)
      (currencies_a & currencies_b).sort
    end

    private

    def convert_values(fx_rates)
      dropped = 0
      result = @asset_values.filter_map do |v|
        factor = forward_fill_rate(fx_rates, v.date)
        if factor.nil?
          dropped += 1
          next
        end
        ConvertedValue.new(
          date: v.date, open: (v.open * factor).round(4),
          high: (v.high * factor).round(4), low: (v.low * factor).round(4),
          close: (v.close * factor).round(4), volume: v.volume
        )
      end
      if dropped.positive?
        Rails.logger.warn(
          "Currencies::ConverterService: dropped #{dropped} rows for " \
          "#{@source_currency}->#{@target_currency} (no FX data within forward-fill window); " \
          "converted series starts at #{result.first&.date}"
        )
      end
      result
    end

    def load_fx_rates
      pair, invert = find_fx_pair
      return {} unless pair

      fetch_start = @start_date ? @start_date - 14 : nil
      pair.asset_values.by_date_range_ordered(fetch_start, @end_date)
          .each_with_object({}) do |v, h|
            rate = v.close.to_f
            h[v.date] = invert ? (1.0 / rate) : rate unless rate.zero?
          end
    end

    # EURUSD=X: base=EUR, quote=USD → rate = USD per 1 EUR
    #   USD→EUR: price / rate → invert=true
    # USDJPY=X: base=USD, quote=JPY → rate = JPY per 1 USD
    #   USD→JPY: price * rate → invert=false
    def find_fx_pair
      pair = Assets::ForeignExchange.find_by(base_currency: @target_currency, quote_currency: @source_currency)
      return [pair, true] if pair

      pair = Assets::ForeignExchange.find_by(base_currency: @source_currency, quote_currency: @target_currency)
      return [pair, false] if pair

      nil
    end

    def forward_fill_rate(rates, date)
      return rates[date] if rates.key?(date)

      1.upto(14) { |i| return rates[date - i] if rates.key?(date - i) }
      nil
    end
  end
end
