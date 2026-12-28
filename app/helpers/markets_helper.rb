# frozen_string_literal: true

module MarketsHelper
  # Pairs such as EUR/USD move in the fourth decimal; the yen is quoted in units of about a hundred.
  PAIR_PRECISION = 4

  def market_month_address(month) = market_month_path(month.year, month.strftime("%m"))

  def market_dates(dates)
    t("markets.dates", **dates.transform_values { |date| l(date, format: :session) })
  end

  def market_page_dates(page)
    return market_dates(page.dates) unless page.now

    [market_start(page.dates), t("live_quotes.list_note")].join(" ")
  end

  def market_group_dates(group, page)
    return (market_dates(group.dates) if group.dates != page.dates) unless page.now

    market_start(group.dates) if group.first_date != page.dates[:first]
  end

  def market_headlines(figures) = t("markets.summary", **figures.transform_values { |change| article_percent(change) })

  def live_period_attributes(page)
    return {} unless page.now

    live_quotes_attributes("live_period", live_period_markets_path(page.year, page.part))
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
  def market_change(group, row, precision: 1)
    yields = group.key == :yields
    shown = row.change.round(yields ? 2 : precision)
    arrow, colour = { -1 => %w[▼ negative], 1 => %w[▲ positive] }[shown <=> 0]
    figure = yields ? market_points(row.change, shown) : article_percent(row.change, precision: precision)
    tag.span([arrow, figure].compact.join(" "), class: (colour unless yields))
  end

  def market_bar(bars, change)
    bar = tag.span(class: ("is-loss" if change.round(1).negative?),
                   style: "--start: #{bars.start_of(change)}%; --size: #{bars.size_of(change)}%")
    tag.span(bar, class: "market-bar-room", aria: { hidden: true })
  end

  private

  def market_start(dates) = t("markets.since", first: l(dates[:first], format: :session))

  def market_points(change, shown)
    sign = shown.negative? ? ArticlesHelper::MINUS : "+"
    t("markets.points", value: "#{sign}#{article_number(change.abs)}")
  end
end
