# frozen_string_literal: true

module Arena
  # USD-normalized; non-trading days reuse the last close on or before +on+.
  class ValuationService
    include Callable

    def self.usd_rates(positions, on:)
      currencies = positions.map { |position| position.asset.currency_or_usd }.uniq
      return {} if currencies.empty?

      Currencies::ConverterService.rates_to("USD", currencies, on: on)
    end

    # nil when the close or the FX rate is unknown; a missing rate is logged.
    def self.usd_close(position, close:, rates:)
      return nil if close.nil?

      currency = position.asset.currency_or_usd
      rate = rates[currency]
      if rate.nil?
        Rails.logger.warn(
          "Arena::ValuationService: no FX rate for #{currency}->USD " \
          "(round=#{position.arena_round_id}, asset=#{position.asset.symbol}); position excluded from valuation"
        )
        return nil
      end

      close * rate.to_d
    end

    def initialize(round:, on:)
      @round = round
      @on = on
    end

    def call
      positions = @round.positions.status_open.includes(:asset).to_a
      prices = LatestPricesService.call(asset_ids: positions.map(&:asset_id), on: @on)
      rates = self.class.usd_rates(positions, on: @on)

      invested = positions.sum do |position|
        usd_close = self.class.usd_close(position, close: prices[position.asset_id], rates: rates)
        usd_close ? position.shares * usd_close : 0.to_d
      end
      invested + (@round.cash_balance || 0).to_d
    end
  end
end
