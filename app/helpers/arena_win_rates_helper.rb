# frozen_string_literal: true

module ArenaWinRatesHelper
  # "73%" and what it counts, or "3 of 4" while a rate would mislead.
  def arena_trades_won(record)
    counts = { won: arena_count(record.winning_trades_count), closed: arena_count(record.closed_trades_count) }
    return [arena_share(record.win_rate_pct), t("arena.trade_record.won_of", **counts)] if record.enough?

    [t("arena.trade_record.few", **counts), t("arena.trade_record.few_note", count: record.closed_trades_count)]
  end

  # Nil while no strategy stands out at one end.
  def arena_win_rate_extremes(rates)
    most, least = rates.extremes
    return unless most

    t("arena.win_rate.extremes", stake: arena_money(Arena::Backtest::STAKE),
                                 most: most.template.name, most_share: arena_share(most.trade_record.win_rate_pct),
                                 most_value: arena_money(most.final_value), least: least.template.name,
                                 least_share: arena_share(least.trade_record.win_rate_pct),
                                 least_value: arena_money(least.final_value))
  end

  def arena_win_rate_answer(page)
    return arena_win_rate_stocks_answer(page.on_stocks) if page.on_stocks

    often, seldom = page.rates.tallies
    "#{t('arena.win_rate.often', **often)} #{t('arena.win_rate.seldom', **seldom)}"
  end

  def arena_win_rate_scope(page)
    return arena_win_rate_assets(page) unless page.on_stocks

    t("arena.win_rate.on_stocks.scope", strategies: page.templates.size, assets: page.symbols.size,
                                        stocks: arena_count(page.on_stocks.stocks))
  end

  def arena_win_rate_assets(page)
    t("arena.win_rate.scope", strategies: page.templates.size, assets: page.symbols.size,
                              from: arena_date(page.starts_on), to: arena_date(page.data_through))
  end

  def arena_win_rate_stocks_answer(rates)
    t("arena.win_rate.on_stocks.answer", stocks: arena_count(rates.stocks), often: arena_share(rates.often.beat_pct),
                                         seldom: arena_share(rates.seldom.beat_pct))
  end

  def arena_win_rate_drops(page)
    t(page.on_stocks ? "arena.win_rate.on_stocks.drops" : "arena.win_rate.why.drops",
      calmer: arena_count(page.widest.calmer), total: arena_count(page.widest.total))
  end

  def arena_win_rate_left_out(page)
    t(page.on_stocks ? "arena.win_rate.on_stocks.closed" : "arena.win_rate.method.closed",
      count: Arena::Backtest::MIN_CLOSED_TRADES)
  end

  def arena_win_rate_losses(rates)
    t("arena.win_rate.on_stocks.lost", often: arena_share(rates.often.lost_pct),
                                       seldom: arena_share(rates.seldom.lost_pct))
  end

  # What the strategy that wins least often makes and loses on a trade.
  def arena_win_rate_sizes(rates)
    _, least = rates.extremes
    record = least&.trade_record
    return unless record&.average_win_pct && record.average_loss_pct

    t("arena.win_rate.why.sizes", strategy: least.template.name, share: arena_share(record.win_rate_pct),
                                  win: arena_pct(record.average_win_pct), loss: arena_pct(record.average_loss_pct))
  end

  def arena_win_rate_bands_answer(bands)
    least, most = bands.values_at(0, -1).map { |band| arena_share(band.kept) }
    t("arena.win_rate.bands.answer", least: least, most: most) if bands.many? && least && most
  end

  def arena_win_rate_band(band)
    key = { 0 => "lowest", 100 => "highest" }.values_at(band.from, band.to).compact.first || "middle"
    t("arena.win_rate.bands.#{key}", from: arena_share(band.from), to: arena_share(band.to))
  end

  # A link to the test, in bold green when it also beat holding.
  def arena_test_win_rate(result)
    return "—" unless result&.trade_record&.any?

    rate, = arena_trades_won(result.trade_record)
    label = "#{result.example.name}: #{rate}"
    label = t("arena.win_rate.every_test.winner", result: label) if result.beat_holding?
    link_to rate, arena_example_path(**result.example.path_params),
            class: ("arena-beat-holding" if result.beat_holding?), aria: { label: label }
  end
end
