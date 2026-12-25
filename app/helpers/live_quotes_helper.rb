# frozen_string_literal: true

module LiveQuotesHelper
  LIVE_QUOTES_RESUMED_BY = %w[visibilitychange@document live-pause:change@window storage@window].freeze

  # A stream replaces what is in this element and never the element, so its controller goes on.
  def live_quotes_attributes(id, url, **data)
    return {} unless LiveQuotes::Board.enabled?

    { id: id, data: { controller: "live-quotes", live_quotes_url_value: url, **data,
                      action: LIVE_QUOTES_RESUMED_BY.map { |event| "#{event}->live-quotes#resume" }.join(" ") } }
  end

  def instrument_quotes_attributes(asset, currency: nil)
    return {} if asset.retired?

    live_quotes_attributes("live_quote", live_quote_instrument_path(asset.symbol),
                           live_quotes_currency_value: currency.to_s)
  end

  # In the frame of the chart's settings, for the price above it.
  def chosen_currency_tag(code)
    return unless LiveQuotes::Board.enabled?

    tag.div(hidden: true, data: { controller: "chosen-currency", chosen_currency_code_value: code.to_s,
                                  chosen_currency_live_quotes_outlet: "#live_quote" })
  end

  def live_list_attributes(list, url: nil)
    return {} if list.symbols.empty?

    live_quotes_attributes("live_list", url || live_prices_path(price_list_options(list)))
  end

  def price_list_options(list)
    options = { symbols: list.symbols.join(",") }
    options[:extended_hours] = false unless list.extended_hours
    options[:drawn] = true if list.drawn
    options[:yearly] = true if list.yearly
    options[:compared] = true if list.compared
    options
  end

  # With +drawn+, the day's small line beside the change.
  def live_change_partial(drawn) = drawn ? "live_quotes/day_change" : "live_quotes/row_change"

  # The note tells it from a close under the pointer.
  def live_chart_point(live)
    return {} unless live.ahead_of_closes?

    { date: live.date.iso8601, price: live.price, note: (t("live_quotes.day_in_progress") if live.moving?) }.compact
  end

  def chart_readings(asset, chart)
    chart.readings.map do |across, down, at, price|
      [across.round(1), down.round(1),
       "#{l(at, format: t("live_quotes.#{chart.period}.moment"))} · #{instrument_price(asset, price)}"]
    end
  end

  # The dot of a single line has no place on two.
  def pair_readings(chart)
    chart.readings.map do |across, at, changes|
      [across.round(1), 0, [l(at, format: t("live_quotes.day.moment")), *pair_changes(chart, changes)].join(" · ")]
    end
  end

  def pair_changes(chart, changes)
    chart.lines.zip(changes).map { |line, change| "#{line.symbol} #{change ? signed_change(change) : '—'}" }
  end

  def list_price_note(list)
    return t("assets.index.price_note") unless LiveQuotes::Board.enabled? && list.symbols.any?

    list.extended_hours ? t("live_quotes.list_note") : t("live_quotes.session_list_note")
  end

  # Sent by live_quotes_controller.js with each request of a page that its reader has paused.
  def prices_paused? = request.headers["X-Prices-Paused"].present?

  def shown_status(status) = prices_paused? && %i[live delayed].include?(status) ? :paused : status

  # Dated for a copy of the page read later, such as a search engine's.
  def moving_status(live)
    tag.time(t("live_quotes.status.#{shown_status(live.status)}"),
             datetime: live.local_time.iso8601, title: live_quote_time(live.local_time))
  end

  # In the width of a third of a phone.
  def market_status(live)
    return moving_status(live) if live.moving?
    return "#{t('live_quotes.futures')} #{signed_change(live.extended_change)}" if live.extended_today&.futures?

    listed_close(live.date)
  end

  # An open page colours a price that changes. It needs to know whose it is, as rows can change places, and its age.
  def price_data(symbol, price, fetched_at) = { price: price, price_of: symbol, price_at: fetched_at&.to_i }

  def live_price(live, price = live.price, at: live.price_fetched_at, text: instrument_price(live.asset, price), **)
    tag.span(text, data: price_data(live.asset.symbol, price, at), **)
  end

  # +text+ as it is for a price that stays on its last close: +live+ is nil.
  def listed_price(live, text, **) = live ? live_price(live, text: text, **) : text

  # The year takes room, and the last closes of December do without it in January.
  def listed_close(date)
    recent = date.year == Date.current.year || date > Date.current << 6
    t("live_quotes.status.daily", date: l(date, format: t("live_quotes.short_date#{'_and_year' unless recent}")))
  end

  def extended_session(extended) = t("live_quotes.listed_session.#{extended.session}")

  # +localized+ for the pages that write their figures the way of the reader's language, unlike the lists.
  def extended_price(live, localized:)
    price = live.extended_today.price
    localized ? index_price(live, price) : instrument_price(live.asset, price)
  end

  def extended_change_text(live, localized:)
    change = live.extended_change
    localized ? article_percent(change, precision: 2) : signed_change(change)
  end

  # The block writes the change of the last day as large, if not in the instruments' own format.
  def largest_since(live, &)
    since = live.largest_since
    move = "#{live.change.negative? ? 'fall' : 'rise'}#{'_so_far' if live.moving?}"
    t("live_quotes.largest.#{move}", since: since.change ? largest_day(since, &) : first_month(since))
  end

  # For the title of the page's tab, while another one is on screen.
  def tab_price(live)
    return unless live.moving? && live.change && !prices_paused?

    asset = live.asset
    text = t("live_quotes.tab.#{live.status}", price: instrument_price(asset, live.price),
                                               change: signed_change(live.change, points: asset.rate?),
                                               name: asset.common_name)
    tag.span(hidden: true, data: { controller: "tab-price", tab_price_text_value: text, live_quotes_target: "tabPrice",
                                   tab_price_refreshed_at_value: Time.current.to_f,
                                   action: "visibilitychange@document->tab-price#swap" })
  end

  # Kept from page to page, so not one for both languages: each has its own index.
  def header_index_id = "header_index_#{I18n.locale}"

  def header_index_shown?
    opened_on_it = [root_path, instruments_path, current_markets_path, instrument_path(LiveQuotes::HeaderIndex.symbol)]
    LiveQuotes::Board.enabled? && opened_on_it.exclude?(request.path)
  end

  # Shown beside the price during a session only, when it would pass for one of the day.
  def header_index_close(live)
    listed_close(live.date) unless live.moving? || live.extended_today&.futures?
  end

  def market_name(asset) = t("live_quotes.markets.#{asset.symbol.gsub(/\W/, '').downcase}")

  def live_quote_time(local_time)
    t("live_quotes.time", date: l(local_time.to_date, format: :session),
                          time: l(local_time, format: t("live_quotes.clock")),
                          place: live_quote_place(local_time.time_zone.tzinfo.name))
  end

  # The day goes without saying today, and beside a price of the same day (+told+).
  def live_quote_clock(local_time, told: nil)
    today = Time.current.in_time_zone(local_time.time_zone).to_date
    return live_quote_time(local_time) unless [today, told].include?(local_time.to_date)

    "#{l(local_time, format: t('live_quotes.clock'))} #{live_quote_place(local_time.time_zone.tzinfo.name)}"
  end

  # 196,558,036 shares are "197M", or "197 M" in French.
  def short_volume(shares, **)
    format = t("live_quotes.movers.volume_format")
    number_to_human(shares, units: :"live_quotes.movers.volume_units", format: format, **)
  end

  # "$38.1B", with the point of the other figures of a list in French too.
  def short_money(amount, currency)
    return tag.span("—", class: "text-muted") unless amount&.positive?

    "#{currency_unit(currency)}#{short_volume(amount, separator: '.')}"
  end

  def figures_date(figures)
    date = l(figures.date, format: :session)
    figures.moving? ? t("live_quotes.figures.so_far", date: date) : date
  end

  def volume_note(figures)
    return if (share = figures.volume_share).nil?

    t("live_quotes.figures.volume_share", share: share < 1 ? "<1%" : number_to_percentage(share, precision: 0))
  end

  def year_range_note(asset, range)
    t("live_quotes.figures.year_range_note.#{range.position}", percent: year_range_gap(asset, range))
  end

  # Where a price stands between a low and a high, from 0 to 1.
  def range_mark(low, high, price)
    return 0.5 if high <= low

    ((price - low) / (high - low)).to_f.clamp(0, 1).round(3)
  end

  private

  def largest_day(since)
    change = block_given? ? yield(since.change) : signed_change(since.change)
    t("live_quotes.largest.day", date: l(since.date, format: :session), change: change)
  end

  def first_month(since)
    t("live_quotes.largest.start", month: l(since.date, format: t("live_quotes.largest.month")))
  end

  def live_quote_place(zone)
    city = zone.split("/").last
    return city if city == "UTC"

    t("live_quotes.place", city: t("live_quotes.cities.#{city.downcase}", default: city.tr("_", " ")))
  end
end
