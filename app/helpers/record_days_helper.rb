# frozen_string_literal: true

module RecordDaysHelper
  def record_day_values(page)
    { name: page.name, symbol: page.symbol, market: page.market_name, year: page.first_date.year }
  end

  # What differs between a stock and a coin.
  def record_day_text(asset, key, **) = t("record_days.#{asset.kind}.#{key}", name: asset.name, **)

  def record_day_summary(page)
    worst = page.worst.first
    best = page.best.first
    t("record_days.summary", worst: article_percent(worst.change), worst_date: l(worst.date, format: :session),
                             best: article_percent(best.change), best_date: l(best.date, format: :session))
  end

  def record_day_market_text(page)
    count = page.falls_with_market
    total = page.worst.size
    return t("record_days.with_market_always", count: total, market: page.market_name) if count == total

    t("record_days.with_market", count: count, total: total, market: page.market_name)
  end

  def record_day_date(page, day)
    date = l(day.date, format: t("extremes.dates.day"))
    page.new_york_session?(day) ? link_to(date, market_day_address(day.date)) : date
  end
end
