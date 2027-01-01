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
  def link_to_simulation(text, symbol, amount:, start_date:, frequency: "monthly", compare_with: nil, data: {}, **)
    params = { asset_symbol: symbol, amount: amount, start_date: start_date, frequency: frequency,
               comparison_asset_symbol: compare_with }
    link_to(text, investment_simulations_path(params.compact), data: { turbo_prefetch: false, **data }, **)
  end

  def article_date(date) = article_time(date, "long_date")
  def article_short_date(date) = article_time(date, "short_date")
  def article_compact_date(date) = article_time(date, "compact_date")

  def article_growth(growth, precision: 1) = article_percent(growth && ((growth - 1) * 100), precision: precision)

  # +unit+ is false in a table whose header already says that its figures are percentages.
  def article_percent(value, signed: true, precision: 1, unit: true)
    return "—" if value.nil?

    size = value.abs
    formatted = unit ? grouped_percent(size, precision: precision) : grouped_number(size, precision: precision)
    return formatted unless formatted.match?(/[1-9]/)

    sign = if value.negative? then MINUS
           elsif signed then "+"
           end
    "#{sign}#{formatted}"
  end

  # As many more decimals as a small gap needs: "0.0% below" would say there is none.
  def article_gap(value, signed: true, precision: 1)
    precision = (precision..).find { |digits| !value.round(digits).zero? } unless value.to_f.zero?
    article_percent(value, signed: signed, precision: precision)
  end

  def article_money(value, currency = "USD", precision: 0)
    return "—" if value.nil?

    number_to_currency(value, unit: currency_unit(currency), precision: precision)
  end

  def article_number(value, precision: 2)
    return "—" if value.nil?

    grouped_number(value, precision: precision)
  end

  def article_change_class(value, precision: 1)
    return if value.nil? || value.round(precision).zero?

    value.positive? ? "article-up" : "article-down"
  end

  private

  def article_time(date, format)
    tag.time(l(date, format: t("articles.data.format.#{format}")), datetime: date.iso8601)
  end

  def instrument_names
    @instrument_names ||= Asset.all_defined_symbols.to_h { |entry| entry.values_at(:symbol, :name) }
                               .merge(Asset.translated_names)
  end
end
