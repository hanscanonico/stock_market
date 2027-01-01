# frozen_string_literal: true

module ArenaTradingHelpedHelper
  SCOPE = "arena.claude.trading_helped.verdict"

  def arena_trading_helped_summary(helped)
    verdict = helped.verdict
    if verdict.kind == :too_early
      return t(:too_early, scope: SCOPE, count: verdict.rounds, min: Arena::TradingHelped::ENOUGH_ROUNDS)
    end

    [arena_trading_helped_finding(verdict), t(:counted, scope: SCOPE, count: verdict.days, rounds: verdict.rounds),
     arena_trading_helped_too_new(helped)].compact.join(" ")
  end

  def arena_trading_helped_model(row)
    row.model ? arena_short_model_name(row.model) : t("arena.claude.trading_helped.together")
  end

  private

  # A cost reads as points taken off, smallest first.
  def arena_trading_helped_finding(verdict)
    mean = arena_trading_helped_points(verdict.mean.round(1).abs)
    if verdict.kind == :unclear
      return t(arena_trading_helped_direction(verdict.mean), scope: "#{SCOPE}.unclear", mean: mean)
    end

    ends = [verdict.low, verdict.high].map { |value| value.round(1).abs }
    ends.reverse! if verdict.kind == :cost
    t(verdict.kind, scope: SCOPE, mean: mean, days: verdict.days, low: arena_decimal(ends.first, 1),
                    high: arena_trading_helped_points(ends.last))
  end

  # French puts "point" in the singular under 2 ("1,8 point"); the app's I18n has no French plural rule.
  def arena_trading_helped_points(value)
    t(:points, scope: SCOPE, count: value < 2 ? 1 : 2, value: arena_decimal(value, 1))
  end

  def arena_trading_helped_direction(mean)
    if mean.round(1).negative? then :cost
    elsif mean.round(1).positive? then :added
    else :none
    end
  end

  def arena_trading_helped_too_new(helped)
    return if helped.too_new.empty?

    models = helped.too_new.map { |row| arena_model_name(row.model) }
    t(:too_new, scope: SCOPE, count: models.size, models: models.to_sentence)
  end
end
