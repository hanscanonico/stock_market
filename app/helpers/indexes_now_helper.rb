# frozen_string_literal: true

module IndexesNowHelper
  def live_indexes_attributes(now, url: nil)
    return {} if now.symbols.empty?

    live_quotes_attributes("live_indexes", url || live_indexes_path(symbols: now.symbols.join(",")))
  end

  # Written as the history below it, in each language's own format.
  def index_price(live, price = live.price)
    return article_number(price) if live.asset.category == "index"

    article_money(price, live.asset.currency_or_usd, precision: 2)
  end

  def index_largest_since(live) = largest_since(live) { |change| article_percent(change, precision: 2) }

  # The statistics of a page as its indexes stand now.
  def study_now_partial(page) = "#{page.class.module_parent_name.underscore}/now"

  # For the sentence of a page about a period under way.
  def so_far_texts(so_far) = { change: article_percent(so_far.change), as_of: as_of_text(so_far) }

  def as_of_text(figure)
    return t("indexes_now.as_of.price") if figure.moving?

    t("indexes_now.as_of.close", date: l(figure.date, format: :session))
  end

  def index_year_text(index_year, so_far)
    t("indexes_now.year", year: index_year.year, **so_far_texts(so_far))
  end

  def from_record_text(level)
    gap = level.from_record
    side = { -1 => "below", 0 => "level", 1 => "above" }.fetch(gap <=> 0)
    t("indexes_now.#{side}", gap: article_gap(gap.abs, signed: false), date: l(level.record.date, format: :session))
  end
end
