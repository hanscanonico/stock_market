# frozen_string_literal: true

module Arena
  # USD-normalized total value of a round's basket on a given date. Prices are
  # the last available close <= +on+ (so weekends/holidays reuse the prior
  # close); currencies are converted at spot via the existing FX converter.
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

      currency = currency_of(position.asset)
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
      currencies = positions.map { |position| currency_of(position.asset) }.uniq
      return {} if currencies.empty?

      Currencies::ConverterService.rates_to("USD", currencies)
    end

    def currency_of(asset)
      asset.currency.presence || "USD"
    end
  end
end
