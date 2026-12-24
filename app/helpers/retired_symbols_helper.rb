# frozen_string_literal: true

module RetiredSymbolsHelper
  # Why the prices stopped, or what happened to a company whose shares still trade.
  def instrument_notice(show)
    show.asset.retired? ? retired_notice(show.asset) : show.fate_notice
  end

  private

  def retired_notice(asset)
    deal = asset.takeover
    date = l(deal ? deal.closed_on : asset.current_price_date, format: :session)
    return t("retired_symbols.notice", symbol: asset.symbol, date: date) unless deal

    t("retired_symbols.takeover", name: asset.processed_name, symbol: asset.symbol, date: date,
                                  price: instrument_price(asset, deal.cash_per_share))
  end
end
