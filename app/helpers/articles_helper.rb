# frozen_string_literal: true

module ArticlesHelper
  MINUS = "−"

  def article_body(article)
    ArticleBody.new(render(article.partial))
  end

  def link_to_article(id, text = nil, **)
    article = Article.find(id)
    link_to(text ? FrenchSpacing.keep(text) : article.title, article_path(slug: article.slug), **)
  end

  def link_to_instrument(symbol, text = nil, **)
    link_to(text || instrument_names.fetch(symbol, symbol), instrument_path(symbol: symbol), **)
  end

  # Loaded on hover, the page would not know it was visited, and signing in would not lead back to the alerts.
  def link_to_alerts(text, **) = link_to(text, alerts_nav_path, data: { turbo_prefetch: false }, **)

  # Loaded on hover, the page would use up one of a guest's simulations of the day.
  def link_to_simulation(text, symbol, amount:, start_date:, compare_with: nil, data: {}, **)
    params = { asset_symbol: symbol, amount: amount, start_date: start_date, frequency: "monthly",
               comparison_asset_symbol: compare_with }
    link_to(text, investment_simulations_path(params.compact), data: { turbo_prefetch: false, **data }, **)
  end

  def article_date(date) = article_time(date, "long_date")
  def article_short_date(date) = article_time(date, "short_date")
  def article_compact_date(date) = article_time(date, "compact_date")

  # +unit+ is false in a table whose header already says that its figures are percentages.
  def article_percent(value, signed: true, precision: 1, unit: true)
    return "—" if value.nil?

    formatted = number_to_percentage(value.abs, precision: precision, **article_number_format,
                                                format: unit ? t("articles.data.format.percent") : "%n")
    sign = if value.negative? && formatted.match?(/[1-9]/) then MINUS
           elsif signed && value.positive? then "+"
           end
    "#{sign}#{formatted}"
  end

  # As many more decimals as a small gap needs: "0.0% below" would say there is none.
  def article_gap(value, signed: true, precision: 1)
    precision = (precision..).find { |digits| !value.round(digits).zero? } unless value.zero?
    article_percent(value, signed: signed, precision: precision)
  end

  def article_money(value, currency = "USD", precision: 0)
    return "—" if value.nil?

    number_to_currency(value, unit: currency_unit(currency), precision: precision, **article_number_format,
                              format: t("articles.data.format.currency"))
  end

  def article_number(value, precision: 2)
    return "—" if value.nil?

    number_with_precision(value, precision: precision, **article_number_format)
  end

  def article_change_class(value, precision: 1)
    return if value.nil? || value.round(precision).zero?

    value.positive? ? "article-up" : "article-down"
  end

  private

  def article_time(date, format)
    tag.time(l(date, format: t("articles.data.format.#{format}")), datetime: date.iso8601)
  end

  def article_number_format
    { separator: t("articles.data.format.separator"), delimiter: t("articles.data.format.delimiter") }
  end

  def instrument_names
    @instrument_names ||= Asset.all_defined_symbols.to_h { |entry| entry.values_at(:symbol, :name) }
                               .merge(Asset.translated_names)
  end
end
