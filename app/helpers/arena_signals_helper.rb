# frozen_string_literal: true

module ArenaSignalsHelper
  def arena_signals_tally(page)
    t("arena.signals.tally", date: arena_date(page.data_through), count: page.held, total: page.positions.size)
  end

  def arena_signals_week(page)
    bought = page.held(page.changes)
    t("arena.signals.week", days: Arena::SignalsPage::RECENT_DAYS, bought: bought, sold: page.changes.size - bought)
  end

  def arena_signals_held_on(page, symbol)
    positions = page.positions_on(symbol)
    t("arena.trade_record.few", won: page.held(positions), closed: positions.size)
  end

  def arena_position_link(position)
    state = t("arena.signals.positions.#{position.held ? 'invested' : 'cash'}")
    link_to state, arena_example_path(**position.example.path_params),
            class: ("font-semibold" if position.held), aria: { label: "#{position.example.name}: #{state}" }
  end

  def arena_signal_since(position)
    return t("arena.signals.positions.untraded") unless position.since

    t("arena.signals.positions.since", date: l(position.since, format: t("arena.signals.date")))
  end
end
