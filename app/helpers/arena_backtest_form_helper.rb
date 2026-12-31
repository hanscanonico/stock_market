# frozen_string_literal: true

module ArenaBacktestFormHelper
  # The page's title, then what is tested there.
  def arena_form_heading(form)
    case form.kind
    when "rules"
      [t("arena.backtests.new.title"), t("arena.backtests.new.intro")]
    when "arena"
      [t("arena.backtests.new.of_arena", name: Arena::StrategyRegistry.label_for(form.selected_strategy_key)),
       Arena::StrategyRegistry.description_for(form.selected_strategy_key)]
    else
      [t("arena.#{form.kind}.offer.heading"), t("arena.#{form.kind}.offer.own")]
    end
  end

  # What the example in the form does with what it trades there.
  def arena_form_rule(form)
    return form.classic&.idea unless form.template
    return arena_rulebook_sentences(form.rulebook).map { "#{it}." }.join(" ") if arena_exit_replaced?(form)
    return form.template.pitch if form.own_list?

    asset = form.chosen_assets.first if form.rulebook.symbols.one?
    form.template.rule_on(asset ? asset.name_in_text : t("arena.rulebook.form.an_asset"))
  end

  def arena_example_link(example, **)
    link_to(example.name, new_arena_backtest_path(example.params), rel: "nofollow", **)
  end

  # What that example gave. A weekly test of a stock has no page of its own.
  def arena_form_result(form)
    return t("arena.backtests.new.no_result") unless form.example

    page = link_to(t("arena.examples.see"), arena_run_path(form.example)) if form.example.is_a?(Arena::Backtest)
    safe_join([arena_example_line(form.example), page].compact, " ")
  end

  # The examples follow what the form says of the strategy, not the days or the costs of its test.
  def arena_form_data(form)
    return {} if form.origin

    { controller: "form-preview", action: "change->form-preview#refresh",
      form_preview_url_value: new_arena_backtest_path,
      form_preview_left_out_value: %w[authenticity_token starts_on ends_on horizon frictionless] }
  end

  private

  # A profit target or a trailing stop takes the place of the default exit: the example's own sentence would be false.
  def arena_exit_replaced?(form)
    form.template.rulebook.sells_by_default? && !form.rulebook.sells_by_default? && form.rulebook.valid?
  end
end
