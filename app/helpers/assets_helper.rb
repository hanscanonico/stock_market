# frozen_string_literal: true

module AssetsHelper
  def category_display_name(category)
    I18n.t("categories.#{category}", default: category.to_s.titleize)
  end

  def returns_label(cell) = cell[:year] || t("periods.#{cell[:label]}")
  def return_change(cell, points:) = cell[points ? :difference : :value]

  # Four figures at most: a phone has no room for "+228.25%", and ten years of a stock can come to +25,000%.
  # Keep in sync with shortAmount in chart_figures.js.
  def written_return(change, points:)
    return signed_change(change, points: points) if points || change.round(2) < 100

    "+#{grouped_percent(change, precision: change < 1000 ? 1 : 0)}"
  end

  def chart_range_path(asset, range)
    instrument_path(asset.symbol, params: kept_params("start_date", "end_date").merge("range" => range))
  end

  # Whatever else the visitor chose stays: a comparison, a currency, indicators.
  def kept_params(*dropped) = request.query_parameters.except(*dropped, "commit").compact_blank

  # What the lines go from and to: a chart says nothing to those who can't see it.
  def chart_caption(show)
    closes = show.compared? ? compared_closes(show) : charted_closes(show)
    kind = closes_key(show.charted_assets.find(&:traded_by_ticker?) || show.asset)
    [closes, t("assets.show.caption.#{kind}")].compact.join(" ")
  end

  def chart_source(show)
    closes = show.chart_in_page? ? { chart_data: show.chart_data } : { chart_url: chart_address(show) }
    show.compared? ? closes : closes.merge(candles_url: chart_address(show, candles: 1))
  end

  def chart_address(show, **) = chart_instrument_path(show.asset.symbol, **show.chart_params, **)

  def candle_words
    notes = t("shared.chart.candle_spans").transform_values { |span| t("shared.chart.candle_note", span: span) }
    t("shared.chart.candle_words").merge(notes)
  end

  # The note tells it from a close under the pointer.
  def live_chart_point(live)
    return {} unless live.ahead_of_closes?

    day = live.day_in_progress
    { date: live.date.iso8601, price: live.price, low: day&.low, high: day&.high,
      note: (t("live_quotes.day_in_progress") if live.moving?) }.compact
  end

  def indicator_search_words(configs)
    configs.map { |config| "#{t("#{config.i18n_namespace}.title")} #{config.abbr}" }.join(" ").downcase
  end

  def indicator_id(config, part = nil) = ["indicator", config.kind, part].compact.join("_")

  def indicator_blocks(entries, asset:, window:)
    safe_join(entries.map do |entry|
      render "assets/indicator", config: entry[:config], asset: asset,
                                 src: indicator_frame_src(asset, entry[:config], entry[:saved_params], window: window)
    end)
  end

  def indicator_outlet(config)
    return { indicator_paned_indicator_chart_outlet: "##{indicator_id(config)}" } if config.paned?

    { indicator_stock_chart_outlet: "[data-controller~='stock-chart']" }
  end

  def pane_data(config)
    { controller: "paned-indicator-chart", paned_indicator_chart_settings_value: config.pane, pane_kind: config.kind,
      pane_sort_target: "pane", action: "dragover->pane-sort#dragover drop->pane-sort#drop" }
  end

  # An order is kept for members only.
  def pane_sort_data(asset)
    return unless user_signed_in?

    { controller: "pane-sort", pane_sort_reorder_url_value: chart_preference_reorder_instrument_path(asset.symbol) }
  end

  def indicator_frame_src(asset, config, saved_params, window: nil)
    window ||= params.permit(:start_date, :end_date, :display_currency).to_h.symbolize_keys
    indicator_instrument_path(asset.symbol, kind: config.kind, **window, **indicator_src_params(config, saved_params))
  end

  # A member's settings are saved before they are drawn.
  def indicator_form_options(asset, config)
    return { url: indicator_instrument_path(asset.symbol, kind: config.kind), method: :get } unless user_signed_in?

    { url: chart_preference_update_params_instrument_path(asset.symbol, kind: config.kind), method: :patch }
  end

  private

  # The strip has the change of its own periods, up to the current price.
  def charted_closes(show)
    first, last = show.first_and_last_bars.values_at(0, -1)
    ends = { first: charted_close(show, first), first_date: l(first.date, format: :session),
             last: charted_close(show, last), last_date: l(last.date, format: :session) }
    return t("assets.show.caption.one_close", **ends) if first == last
    return t("assets.show.caption.from_to", **ends) unless show.change_untold?

    t("assets.show.caption.from_to_change", **ends, change: period_move(show))
  end

  def charted_close(show, bar) = instrument_price(show.asset, bar.close, currency: show.price_currency)

  def period_move(show)
    stats = show.price_stats
    price_move(show.asset, stats[show.asset.rate? ? :points : :percent_change],
               amount: stats[:price_change], price: stats[:last_price], currency: show.price_currency)
  end

  def indicator_src_params(config, saved_params)
    kind = config.kind.to_s
    if config.period_free?
      out = { "#{kind}_enabled": "1" }
      out[:"#{kind}_params"] = saved_params.except("periods") if config.params.any? && saved_params.any?
      out
    else
      periods = saved_params.fetch("periods", [config.default_period])
      { "#{kind}_periods": periods }
    end
  end
end
