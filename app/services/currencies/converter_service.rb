# frozen_string_literal: true

module Currencies
  class ConverterService
    include Callable

    FORWARD_FILL_WINDOW = 14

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
      first_rate(from: from, to: to, missing: "no FX rate for #{from}->#{to}") do |pair|
        pair.current_price if pair.current_price&.positive?
      end
    end

    # Unbounded forward-fill: on the newest bar date this matches .spot_rate.
    def self.rate_on(from:, to:, on:)
      first_rate(from: from, to: to, missing: "no FX rate for #{from}->#{to} on #{on}") { |pair| pair.close_on(on) }
    end

    def self.first_rate(from:, to:, missing:)
      return 1.0 if from == to

      Assets::ForeignExchange.pairs_between(from: from, to: to).each do |pair, inverted|
        price = yield(pair)
        next if price.nil?

        return inverted ? 1.0 / price.to_f : price.to_f
      end

      Rails.logger.warn("Currencies::ConverterService: #{missing}")
      nil
    end
    private_class_method :first_rate

    def self.rates_to(target_currency, from_currencies, on:)
      from_currencies.index_with do |currency|
        rate_on(from: currency, to: target_currency, on: on)
      end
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
      pair, invert = Assets::ForeignExchange.pair_between(from: @source_currency, to: @target_currency)
      return {} unless pair

      fetch_start = @start_date ? @start_date - FORWARD_FILL_WINDOW : nil
      pair.asset_values.by_date_range(fetch_start, @end_date)
          .each_with_object({}) do |v, h|
            rate = v.close.to_f
            h[v.date] = invert ? (1.0 / rate) : rate unless rate.zero?
          end
    end

    def forward_fill_rate(rates, date)
      return rates[date] if rates.key?(date)

      1.upto(FORWARD_FILL_WINDOW) { |i| return rates[date - i] if rates.key?(date - i) }
      nil
    end
  end
end
