# frozen_string_literal: true

module ArenaSignalsHelper
  def arena_signals_answer(page)
    share = { 0 => "none", page.total => "all" }.fetch(page.held, "some")
    t(share, scope: "arena.signals.tally", date: arena_date(page.data_through), count: page.held, total: page.total)
  end

  def arena_signals_week(page)
    t("arena.signals.week", days: Arena::SignalsPage::RECENT_DAYS, bought: page.bought, sold: page.sold)
  end

  def arena_position_link(position)
    state = t(position.state, scope: "arena.signals.positions")
    link_to state, arena_example_path(**position.example.path_params),
            class: ("font-semibold" if position.held),
            aria: { label: t("arena.signals.positions.label", state: state, test: position.example.name) }
  end

  # The year only when it isn't the one of the prices.
  def arena_signal_since(position, data_through)
    return t("arena.signals.positions.untraded") unless position.since

    format = position.since.year == data_through.year ? "day" : "date"
    t("arena.signals.positions.since", date: l(position.since, format: t(format, scope: "arena.signals")))
  end
end
