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

    [arena_rulebook_universe(recipe), *arena_order_sentences(recipe),
     (arena_rank_sentence(recipe) unless recipe.rank_by == Arena::Rulebook::RANKINGS.first)].compact.join(". ")
  end

  # Short enough for the name of a line on a chart.
  def arena_recipe_label(recipe)
    return arena_recipe_summary(recipe) unless recipe.is_a?(Arena::Rulebook)

    "#{arena_rulebook_universe(recipe)}. #{arena_buy_sentence(recipe)}"
  end

  def arena_rulebook_sentences(rulebook)
    [t("arena.rulebook.trades", universe: arena_rulebook_universe(rulebook)),
     *arena_order_sentences(rulebook),
     arena_rank_sentence(rulebook),
     *arena_unquoted_watch_sentences(rulebook)].compact
  end

  # What an alert on a rule waits for. +params+ fill in the form of the alert.
  def arena_alert_condition(params) = arena_rule_in_text(Arena::Rule.new(params.except("asset_id"))).upcase_first

  # +recipe+ is a class: Arena::Mix or Arena::Rotation.
  def arena_schedule_options(recipe)
    recipe::SCHEDULE.keys.map { |key| [t("arena.#{recipe.model_name.element}.form.schedule.#{key}"), key] }
  end

  def arena_refuge_options(assets)
    [[t("arena.rotation.form.cash"), Arena::Rotation::CASH], *asset_picker_options(assets)]
  end

  # What people call it: KO, LVMH, Gold.
  def arena_symbol_name(symbol) = Asset.named(symbol).common_name

  private

  def arena_symbol_names(symbols) = symbols.map { |symbol| arena_symbol_name(symbol) }.to_sentence
  def arena_refuge_name(rotation) = rotation.refuge_symbol && arena_symbol_name(rotation.refuge_symbol)

  def arena_rulebook_universe(rulebook)
    return arena_symbol_names(rulebook.symbols) if rulebook.symbols.any?

    rulebook.category ? category_display_name(rulebook.category) : t("arena.rulebook.any_category")
  end

  def arena_order_sentences(rulebook)
    [arena_buy_sentence(rulebook), arena_sell_sentence(rulebook), *arena_limit_sentences(rulebook)].compact
  end

  def arena_rank_sentence(rulebook)
    t("arena.rulebook.ranks.#{rulebook.rank_by}") unless rulebook.symbols.one?
  end

  def arena_buy_sentence(rulebook)
    t("arena.rulebook.buys", rules: arena_rule_list(rulebook.buy, "and"))
  end

  def arena_sell_sentence(rulebook)
    return t("arena.rulebook.sells_by_default", count: rulebook.buy.size) if rulebook.sells_by_default?

    t("arena.rulebook.sells", rules: arena_rule_list(rulebook.sell, "or")) if rulebook.sell.any?
  end

  # One for the limits measured from the price paid, one for the limit measured from the peak.
  def arena_limit_sentences(rulebook)
    limits = rulebook.limits.transform_values { |percent| arena_quantity(percent, precision: 2) }
    [limits.except(:trailing_stop), limits.slice(:trailing_stop)].compact_blank.map do |group|
      t("arena.rulebook.limits.#{group.keys.join('_and_')}", **group)
    end
  end

  def arena_unquoted_watch_sentences(rulebook)
    watched = rulebook.watched_symbols
    return [] if watched.empty?

    (watched - Asset.still_quoted.where(symbol: watched).pluck(:symbol)).map do |symbol|
      t("arena.rulebook.watched.unquoted", asset: arena_symbol_name(symbol))
    end
  end

  def arena_rule_list(rules, word)
    rules.map { |rule| arena_rule_in_text(rule) }.join(" #{t("arena.rulebook.#{word}")} ")
  end

  def arena_rule_in_text(rule)
    return arena_watched_rule_in_text(rule.displayed) if rule.watched?

    alert_condition_summary(rule) { |spec| arena_series_in_text(spec) }
  end

  # "the VIX is above 30", "QQQ is above its 200-day average", "the VIX has its 14-day RSI below 30".
  def arena_watched_rule_in_text(rule)
    asset = arena_watched_name(Asset.named(rule.watch))
    line = if rule.threshold.present? then arena_watched_number(rule.threshold, rule.watch)
           else arena_series_in_text(Indicators::IndicatorSpec.compare(rule))
           end
    return t("arena.rulebook.watched.price", asset:, comparator: t("alerts.comparators.#{rule.comparator}"), line:) if
      rule.indicator_kind == "price"

    t("arena.rulebook.watched.indicator", asset:, series: arena_series_in_text(Indicators::IndicatorSpec.left(rule)),
                                          side: t("arena.rulebook.watched.sides.#{rule.comparator}"), line:)
  end

  # A rate and a pair have no name that a sentence can start with: "the US 10 Year Treasury yield", "the EUR/USD rate".
  def arena_watched_name(asset)
    case asset.category
    when "interest_rate" then t("arena.rulebook.watched.rate", name: asset.processed_name.sub(/\A\p{Lu}(?=\p{Ll})/,
                                                                                              &:downcase))
    when "foreign_exchange" then t("arena.rulebook.watched.pair", pair: asset.symbol.delete_suffix("=X").insert(3, "/"))
    else asset.name_in_text
    end
  end

  # In the instrument's own unit: an index has points, a rate percent, a share its currency.
  def arena_watched_number(number, symbol)
    case Asset.category_for_symbol(symbol)
    when "index", "foreign_exchange" then alert_number(number)
    when "interest_rate" then t("arena.rulebook.watched.percent", number: alert_number(number))
    else number_to_currency(number, unit: currency_unit(Asset.currency_for_symbol(symbol)[:currency]),
                                    precision: 2, strip_insignificant_zeros: true)
    end
  end

  # "its 50-day average" for the series that most rules read, and the usual "ADX (14)" for the others.
  def arena_series_in_text(spec)
    key = [spec.output.presence || "value", *("before" if spec.previous_bar?)].join("_")
    t("arena.rulebook.series.#{spec.kind}.#{key}", days: spec.period, default: alert_series_label(spec))
  end

  def arena_mix_sentences(mix)
    percent = ->(number) { arena_quantity(number, precision: 2) }
    parts = mix.parts.map do |part|
      t("arena.mix.part", percent: percent.call(part.percent), asset: arena_symbol_name(part.symbol))
    end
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
    t("arena.rotation.#{kind}", assets: arena_symbol_names(rotation.listed), count: rotation.places,
                                months: t("arena.rotation.months", count: rotation.months),
                                refuge: arena_refuge_name(rotation) || t("arena.rotation.in_cash"))
  end

  def arena_rotation_refuge(rotation)
    kind = rotation.refuge_symbol ? "asset" : (rotation.refuge || "none")
    t("arena.rotation.instead.#{kind}", asset: arena_refuge_name(rotation), count: rotation.places)
  end
end
