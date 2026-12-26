# frozen_string_literal: true

module AssetComparisonHelper
  def compare_button
    to_the_picker = { controller: "unfold", unfold_field_value: "compare_with", action: "unfold#open" }
    tag.button(t("assets.show.compare"), type: "button", class: "btn btn-outline btn-sm",
                                         data: { **to_the_picker, keep_focus_target: "fallback" })
  end

  def stop_comparing_link(show)
    words = t("assets.show.stop_comparing", symbol: show.comparison_asset.symbol)
    link_to "#{show.comparison_asset.symbol} ✕",
            instrument_path(show.asset.symbol, params: kept_params("compare_with", "comparison_mode")),
            class: "btn btn-outline btn-sm", rel: "nofollow", title: words, aria: { label: words },
            data: { keep_focus_target: "fallback" }
  end

  def returns_note(show)
    currency = show.returns_currency
    return unless currency || show.returns_compared?

    ends = { currency: currency, date: l(show.returns_strip.first[:until], format: :session) }
    return t("assets.show.converted_returns", **ends) unless show.returns_compared?

    currency ? t("assets.show.shared_returns_converted", **ends) : t("assets.show.shared_returns", **ends)
  end

  # A phone has no room for the unit of two rates, which the sentence under the chart gives.
  def compared_return(change, points:)
    number, unit = written_return(change, points: points).split(" ", 2)
    safe_join([number, (tag.span(unit, class: "visually-hidden-mobile") if unit)].compact, " ")
  end

  def compared_closes(show)
    return unless (period = show.shared_period)

    days = { from: l(period.first.date, format: :session), to: l(period.last.date, format: :session) }
    show.comparing_rates? ? compared_rates(show, period, days) : compared_changes(show, period, days)
  end

  private

  # The gap is that of the changes as they are written, so that a reader can count it again.
  def compared_changes(show, period, days)
    first, second = show.compared_assets.zip(period.changes.map { it.round(2) })
    return changes_with_a_rate(first, second, days) if show.compared_assets.any?(&:rate?)

    (winner, higher), (loser, lower) = second.last > first.last ? [second, first] : [first, second]
    t("assets.show.caption.#{lower == higher ? 'same_change' : 'outperformed'}",
      **days, winner: winner.processed_name, loser: loser.processed_name, points: grouped_number(higher - lower),
              winner_change: signed_change(higher), loser_change: signed_change(lower))
  end

  # A rate that rises more than a stock hasn't done better than it.
  def changes_with_a_rate((first, first_change), (second, second_change), days)
    t("assets.show.caption.changes", **days, first: first.processed_name, first_change: signed_change(first_change),
                                             second: second.processed_name, second_change: signed_change(second_change))
  end

  def compared_rates(show, period, days)
    first, second = show.compared_assets
    ends = [period.first, period.last]
    (first_start, second_start), (first_end, second_end) = ends.map do |day|
      show.compared_assets.zip(day.closes).map { |asset, close| instrument_price(asset, close) }
    end
    gap_start, gap_end = ends.map { |day| signed_change(day.gap, points: true) }
    t("assets.show.caption.rates", **days, first: first.processed_name, second: second.processed_name,
                                           first_start:, second_start:, first_end:, second_end:, gap_start:, gap_end:)
  end
end
