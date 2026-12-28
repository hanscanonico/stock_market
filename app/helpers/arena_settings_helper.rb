# frozen_string_literal: true

module ArenaSettingsHelper
  def arena_indicator_settings_answer(page)
    tally = { total: page.total, better: page.better, worse: page.worse, same: page.same }
    tally.transform_values! { |count| arena_count(count) }
    t("arena.indicator_settings.verdict", strategies: page.strategies_count, **tally)
  end

  # A rule's number in words, such as "RSI, 14 days".
  def arena_setting_name(setting)
    value = arena_setting_number(setting, setting.value)
    return t("arena.indicator_settings.numbers.#{setting.field}", value: value) unless setting.indicator

    indicator = t("arena.indicator_settings.indicators.#{setting.indicator}",
                  default: IndicatorConfig::REGISTRY.fetch(setting.indicator.to_sym).abbr)
    t("arena.indicator_settings.numbers.#{setting.field}", indicator: indicator, value: value)
  end

  def arena_setting_number(setting, value)
    number = arena_quantity(value, precision: 10)
    setting.limit? ? t("arena.indicator_settings.percent", value: number) : number
  end

  # In percent, but for the numbers of a rotation: they are so small that a step is one or two more or fewer.
  def arena_setting_step(step, of_rotation: false)
    return format("%+d", step / 10) if of_rotation

    t("arena.indicator_settings.step", sign: step.negative? ? "-" : "+", percent: step.abs)
  end

  def arena_widest_setting(test)
    t("arena.indicator_settings.widest_html",
      test: link_to(test.example.name, arena_example_path(**test.example.path_params)), **arena_setting_amounts(test))
  end

  def arena_setting_test_line(test)
    dates = { from: arena_date(test.usual.starts_on), to: arena_date(test.usual.data_through) }
    [t("arena.indicator_settings.example.line", **dates, **arena_setting_amounts(test)),
     t("arena.indicator_settings.example.better", count: test.better, total: test.total)].join(" ")
  end

  def arena_settings_check_line(test)
    [t("arena.settings_check.line", stake: arena_money(Arena::Backtest::STAKE), **arena_setting_amounts(test)),
     t("arena.indicator_settings.example.better", count: test.better, total: test.total)].join(" ")
  end

  # What to keep in mind of a finished check. +left_out+ says why some versions have no amount.
  def arena_settings_check_caveats(panel, left_out: t("arena.settings_check.dash"))
    waited = panel.longest_wait
    [t("arena.settings_check.note"),
     (t("arena.settings_check.waited", count: waited) if waited.positive?),
     (left_out if panel.test.untried_steps?)].compact
  end

  private

  def arena_setting_amounts(test)
    { usual: arena_money(test.usual.became), lowest: arena_money(test.lowest), highest: arena_money(test.highest) }
  end
end
