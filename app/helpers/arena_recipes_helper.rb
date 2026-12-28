# frozen_string_literal: true

# A strategy that users wrote themselves, an Arena::Recipe, in sentences.
module ArenaRecipesHelper
  # +in_rounds+: of a fixed length, which cut across the schedule of a recipe that has one.
  def arena_recipe_sentences(recipe, in_rounds: false)
    return arena_rulebook_sentences(recipe) if recipe.is_a?(Arena::Rulebook)

    sentences = recipe.is_a?(Arena::Mix) ? arena_mix_sentences(recipe) : arena_rotation_sentences(recipe)
    in_rounds ? [*sentences, t("arena.recipe.each_round")] : sentences
  end

  # In one line, to tell a test from another in a list.
  def arena_recipe_summary(recipe)
    return arena_recipe_sentences(recipe).first unless recipe.is_a?(Arena::Rulebook)

    "#{arena_rulebook_universe(recipe)}. #{arena_buy_sentence(recipe)}"
  end

  # +recipe+ is a class: Arena::Mix or Arena::Rotation.
  def arena_schedule_options(recipe)
    recipe::SCHEDULE.keys.map { |key| [t("arena.#{recipe.model_name.element}.form.schedule.#{key}"), key] }
  end

  def arena_refuge_options(assets)
    [[t("arena.rotation.form.cash"), Arena::Rotation::CASH], *asset_picker_options(assets)]
  end

  private

  def arena_mix_sentences(mix)
    percent = ->(number) { arena_quantity(number, precision: 2) }
    parts = mix.parts.map { |part| t("arena.mix.part", percent: percent.call(part.percent), symbol: part.symbol) }
    [t("arena.mix.holds", parts: parts.to_sentence),
     (t("arena.mix.cash", percent: percent.call(mix.cash_percent)) if mix.cash_percent.positive?),
     (t("arena.mix.rebalances.#{mix.rebalance}") if mix.drifts?)].compact
  end

  def arena_rotation_sentences(rotation)
    [arena_rotation_choice(rotation), (arena_rotation_refuge(rotation) if rotation.listed.many?),
     t("arena.rotation.chooses_again.#{rotation.rebalance}")].compact
  end

  def arena_rotation_choice(rotation)
    kind = if rotation.listed.one? then "holds_single"
           elsif rotation.holds_all? then "holds_all"
           else "holds"
           end
    t("arena.rotation.#{kind}", symbols: rotation.listed.to_sentence, count: rotation.places,
                                months: t("arena.rotation.months", count: rotation.months),
                                refuge: rotation.refuge_symbol || t("arena.rotation.in_cash"))
  end

  def arena_rotation_refuge(rotation)
    kind = rotation.refuge_symbol ? "asset" : (rotation.refuge || "none")
    t("arena.rotation.instead.#{kind}", symbol: rotation.refuge_symbol, count: rotation.places)
  end
end
