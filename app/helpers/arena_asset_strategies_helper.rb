# frozen_string_literal: true

module ArenaAssetStrategiesHelper
  def arena_asset_label(symbol) = t("arena.examples.assets.#{symbol.downcase}.label")

  # A column's asset, linked to its own page once it has one; +results+ knows which do.
  def arena_asset_heading(symbol, results)
    link_to_if results.compared.key?(symbol), arena_asset_label(symbol), arena_asset_strategies_path(symbol.downcase)
  end

  # English opens with the asset's label, French has it inside a sentence.
  def arena_asset_strategies_title(page)
    t("arena.asset_strategies.seo_title", label: arena_asset_label(page.symbol), asset: page.asset_in_text,
                                          total: page.total)
  end

  def arena_best_strategy(page)
    t(page.beaten? ? "behind" : "ahead", scope: "arena.asset_strategies.best",
                                         best: page.best.name, total: page.total, asset: page.asset_in_text,
                                         stake: arena_money(Arena::Backtest::STAKE),
                                         value: arena_money(page.best.value), holding: arena_money(page.holding.value))
  end

  def arena_row_win_rate(row) = row.record&.any? ? arena_trades_won(row.record).first : "—"

  def arena_asset_chart_note(page)
    t(page.best == page.calmest ? "two" : "three", scope: "arena.asset_strategies.chart")
  end

  def arena_calmest_strategy(page)
    t("arena.asset_strategies.calmest", calmest: page.calmest.name, drop: arena_pct(page.calmest.drop),
                                        holding: arena_pct(page.holding.drop))
  end
end
