# frozen_string_literal: true

module Assistant
  class RunScreener < Tool
    MOST = 50
    PERIOD = { type: "integer", description: "In days, for indicators that take one" }.freeze
    OUTPUT = { type: "string", description: "Which value, for indicators with several, such as signal for macd" }.freeze

    tool_name "run_screener"
    title "Find assets by an indicator"
    description "Finds the assets whose indicator meets one condition at the last daily close, against a threshold " \
                "or another indicator: RSI 14 below 30, or SMA 50 crossing above SMA 200. The free plan has a few " \
                "scans a day."
    takes({
      indicator: { type: "string", enum: INDICATORS }, period: PERIOD, output: OUTPUT,
      comparator: { type: "string", enum: IndicatorAlert::COMPARATORS },
      threshold: { type: "number", description: "The value to compare with, unless compare_indicator is given" },
      compare_indicator: { type: "string", enum: ["price", *INDICATORS] },
      compare_period: PERIOD, compare_output: OUTPUT,
      category: { type: "string", enum: Screeners::AssetScope::CHOICES, description: "Every asset unless given" }
    }, required: %w[indicator comparator])
    annotations(**READS)

    def answer(**asked)
      screen = screen_for(**asked)
      return I18n.t("assistant.empty_watchlist") if screen.empty_watchlist?

      raise Refusal, screen.criteria.errors.full_messages.to_sentence unless screen.criteria.valid?

      spend_scan(screen.scan_fingerprint)
      results_of(screen)
    end

    private

    def screen_for(indicator:, comparator:, category: "all", threshold: nil, compare_indicator: nil, **sides)
      left = operand(indicator, sides[:period], sides[:output])
      right = operand(compare_indicator, sides[:compare_period], sides[:compare_output])
      compared = { compare_kind: right[:indicator_kind], compare_period: right[:period],
                   compare_output: right[:output] }
      params = { **left, **compared, comparator: comparator, threshold: threshold, category: category }
      Screeners::IndexPage.build(params: params, ability: Ability.new(user), user: user)
    end

    # With the usual period, and the output of an indicator that has only one.
    def operand(kind, period, output)
      config = IndicatorConfig::REGISTRY[kind&.to_sym] or return { indicator_kind: kind }
      outputs = config.alert_outputs.keys
      output ||= outputs.first if outputs.one?
      unless outputs.include?(output)
        raise Refusal, I18n.t("assistant.metrics", indicator: config.abbr, outputs: outputs.join(", "))
      end

      { indicator_kind: kind, period: (period || config.default_period if config.takes_period?), output: output }
    end

    def spend_scan(fingerprint)
      return if allowance.spend(fingerprint)

      raise Refusal, I18n.t("assistant.limits.scans", limit: allowance.limit, url: pricing_url)
    end

    def results_of(screen)
      matches = farthest_first(screen)
      { matches_found: matches.size, scans_left_today: allowance.remaining,
        note: note_beyond(MOST, matches.size),
        matches: matches.first(MOST).map { |match| row(match) } }.compact
    end

    # In the same order each time, also among equals.
    def farthest_first(screen)
      sign = Indicators::Comparator.upward?(screen.criteria.comparator) ? -1 : 1
      screen.matches.sort_by { |match| [sign * match[:value].to_f, match[:asset].symbol] }
    end

    def row(match)
      asset = match[:asset]
      figures = { category: asset.category, value: AssetFacts.figure(match[:value]), as_of: match[:bar_date],
                  last_close: AssetFacts.figure(asset.current_price), closed_on: asset.current_price_date }
      { **AssetFacts.identity(asset), **figures }
    end

    def allowance = @allowance ||= Screeners::Allowance.new(user)
  end
end
