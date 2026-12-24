# frozen_string_literal: true

module MarketDaysHelper
  def market_day_address(day) = market_day_path(day.year, day.strftime("%m"), day.strftime("%d"))

  def market_day_date(day) = l(day, format: t("articles.data.format.long_date"))
  def market_day_in_words(day) = l(day, format: t("market_days.date"))

  # "The S&P 500 fell 11.98% to 2,386.13 points."
  def market_day_close(close)
    direction = { 1 => "rise", 0 => "flat", -1 => "fall" }.fetch(close.change <=> 0)
    change = article_gap(close.change.abs, signed: false, precision: 2)
    text = t("market_days.closes.#{close.index}.#{direction}", change: change, level: article_number(close.level))
    close.since ? "#{text} #{t('market_days.closes.since', date: l(close.since, format: :session))}" : text
  end

  def market_day_description(page)
    groups = page.groups.map { |group| t("markets.groups.#{group.key}.title") }.to_sentence
    t("market_days.seo.description", summary: market_day_summary(page), groups: groups)
  end

  def market_day_summary(page) = page.indexes.map { |close| market_day_close(close) }.join(" ")
end
