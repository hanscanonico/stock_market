# frozen_string_literal: true

module ArenaComparisonHelper
  # [before, after]: the settings that only one of the two backtests has.
  def arena_changed_settings(comparison)
    before, after = [comparison.before, comparison.after].map { |side| arena_backtest_settings(side.backtest) }
    [before - after, after - before]
  end

  private

  def arena_backtest_settings(backtest)
    recipe = backtest.recipe
    rules = recipe ? arena_recipe_sentences(recipe) : [backtest.strategy_label]
    settings = backtest.settings.map { |key, value| [t("arena.agents.form.param_labels.#{key}"), value] }
    settings << [t("arena.backtests.index.horizon"), t("arena.horizons.#{backtest.horizon}")]
    [*rules, *settings.map { |name, value| t("arena.comparison.setting", name: name, value: value) },
     t("arena.comparison.#{backtest.frictionless? ? 'free' : 'paid'}")]
  end
end
