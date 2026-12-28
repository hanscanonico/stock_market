# frozen_string_literal: true

# A strategy that users wrote themselves, an Arena::Rulebook or an Arena::Mix, in sentences.
module ArenaRecipesHelper
  def arena_recipe_sentences(recipe)
    recipe.is_a?(Arena::Mix) ? arena_mix_sentences(recipe) : arena_rulebook_sentences(recipe)
  end

  # In one line, to tell a test from another in a list.
  def arena_recipe_summary(recipe)
    return arena_mix_sentences(recipe).first if recipe.is_a?(Arena::Mix)

    "#{arena_rulebook_universe(recipe)}. #{arena_buy_sentence(recipe)}"
  end

  def arena_rebalance_options = Arena::Mix::SCHEDULE.keys.map { |key| [t("arena.mix.form.schedule.#{key}"), key] }

  private

  def arena_mix_sentences(mix)
    percent = ->(number) { arena_quantity(number, precision: 2) }
    parts = mix.parts.map { |part| t("arena.mix.part", percent: percent.call(part.percent), symbol: part.symbol) }
    [t("arena.mix.holds", parts: parts.to_sentence),
     (t("arena.mix.cash", percent: percent.call(mix.cash_percent)) if mix.cash_percent.positive?),
     (t("arena.mix.rebalances.#{mix.rebalance}") if mix.drifts?)].compact
  end
end
