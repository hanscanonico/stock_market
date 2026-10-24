# frozen_string_literal: true

module Arena
  # USD-normalized; non-trading days reuse the last close on or before +on+.
  class ValuationService
    include Callable

    def initialize(round:, on:)
      @round = round
      @on = on
    end

    def call
      positions = @round.positions.status_open.includes(:asset).to_a
      prices = LatestPricesService.call(asset_ids: positions.map(&:asset_id), on: @on)
      rates = rates_for(positions)

      invested = positions.sum { |pos| position_value(pos, prices, rates) }
      invested + (@round.cash_balance || 0).to_d
    end

    private

    def position_value(position, prices, rates)
      close = prices[position.asset_id]
      return 0.to_d if close.nil?

      currency = position.asset.currency_or_usd
      rate = rates[currency]
      if rate.nil?
        Rails.logger.warn(
          "Arena::ValuationService: no FX rate for #{currency}->USD " \
          "(round=#{@round.id}, asset=#{position.asset.symbol}); position excluded from valuation"
        )
        return 0.to_d
      end

      position.shares * close * rate.to_d
    end

    def rates_for(positions)
      currencies = positions.map { |position| position.asset.currency_or_usd }.uniq
      return {} if currencies.empty?

      Currencies::ConverterService.rates_to("USD", currencies)
    end
  end
end
