# frozen_string_literal: true

module MarketsHelper
  # Pairs such as EUR/USD move in the fourth decimal; the yen is quoted in units of about a hundred.
  PAIR_PRECISION = 4

  def market_month_address(month) = market_month_path(month.year, month.strftime("%m"))

  def market_dates(dates)
    t("markets.dates", **dates.transform_values { |date| l(date, format: :session) })
  end

  def market_level(group, row)
    case group.key
    when :us_stocks then article_number(row.close)
    when :yields then article_percent(row.close, signed: false, precision: 2)
    when :currencies then article_number(row.close, precision: row.close < 10 ? PAIR_PRECISION : 2)
    else article_money(row.close, precision: 2)
    end
  end

  # A rise in yields is good news for savers and bad news for bondholders, so it takes no colour.
  def market_change_class(group, row)
    return if group.key == :yields

    row.change.negative? ? "negative" : "positive"
  end

  def market_change(group, row)
    return article_percent(row.change) unless group.key == :yields

    sign = row.change.negative? ? ArticlesHelper::MINUS : "+"
    t("markets.points", value: "#{sign}#{article_number(row.change.abs)}")
  end
end
