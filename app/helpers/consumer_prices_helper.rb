# frozen_string_literal: true

# The source that the terms of the BLS ask for wherever its figures are used (ADR 0052).
module ConsumerPricesHelper
  def consumer_prices_source(read_on:, skipped:)
    months = skipped.map { month_and_year(it) }.to_sentence
    safe_join([t("consumer_prices.source", date: l(read_on, format: t("articles.data.format.long_date"))),
               (t("consumer_prices.skipped", count: skipped.size, months: months) if skipped.any?),
               t("consumer_prices.disclaimer_html")].compact, " ")
  end
end
