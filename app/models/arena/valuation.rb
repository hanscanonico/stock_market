# frozen_string_literal: true

module Arena
  # USD-normalized; non-trading days reuse the last close on or before +on+.
  class Valuation
    # nil when the close or the FX rate is unknown; a missing rate is logged.
    def self.usd_close(position, close:, rates:)
      return nil if close.nil?

      currency = position.asset.currency_or_usd
      rate = rates[currency]
      if rate.nil?
        Rails.logger.warn(
          "Arena::Valuation: no FX rate for #{currency}->USD " \
          "(round=#{position.arena_round_id}, asset=#{position.asset.symbol}); position excluded from valuation"
        )
        return nil
      end

      close * rate.to_d
    end

    def initialize(market:, on:)
      @market = market
      @on = on
    end

    def usd_rates(positions)
      currencies = positions.map { |position| position.asset.currency_or_usd }.uniq
      return {} if currencies.empty?

      @market.usd_rates(currencies, on: @on)
    end

    def total(positions, cash:)
      prices = @market.closes(positions.map(&:asset_id), on: @on)
      rates = usd_rates(positions)

      invested = positions.sum do |position|
        usd_close = self.class.usd_close(position, close: prices[position.asset_id], rates: rates)
        usd_close ? position.shares * usd_close : 0.to_d
      end
      invested + (cash || 0).to_d
    end
  end
end
