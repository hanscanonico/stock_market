# frozen_string_literal: true

module ArenaTradingHelpedHelper
  SCOPE = "arena.claude.trading_helped.verdict"

  def arena_trading_helped_summary(helped)
    verdict = helped.verdict
    if verdict.kind == :too_early
      return t(:too_early, scope: SCOPE, count: verdict.rounds, min: Arena::TradingHelped::ENOUGH_ROUNDS)
    end

    [arena_trading_helped_range(verdict), t(:median, scope: SCOPE, median: arena_points(verdict.median)),
     arena_trading_helped_most(verdict), t(:overlap, scope: SCOPE), arena_trading_helped_too_new(helped)]
      .compact.join(" ")
  end

  def arena_trading_helped_model(row)
    row.model ? arena_short_model_name(row.model) : t("arena.claude.trading_helped.together")
  end

  private

  # A loss reads as points taken off, smallest first; an unclear range keeps its signs.
  def arena_trading_helped_range(verdict)
    ends = [verdict.low, verdict.high].map { |value| value.round(1) + 0 }
    ends = case verdict.kind
           when :cost then ends.reverse.map { |value| arena_decimal(value.abs, 1) }
           when :unclear then ends.map { |value| arena_points(value, precision: 1) }
           else ends.map { |value| arena_decimal(value, 1) }
           end
    t(verdict.kind, scope: SCOPE, days: verdict.days, low: ends.first, high: ends.last)
  end

  def arena_trading_helped_most(verdict)
    t(:most, scope: SCOPE, count: verdict.most, rounds: verdict.rounds) if verdict.most
  end

  def arena_trading_helped_too_new(helped)
    return if helped.too_new.empty?

    models = helped.too_new.map { |row| arena_model_name(row.model) }
    t(:too_new, scope: SCOPE, count: models.size, models: models.to_sentence)
  end
end
