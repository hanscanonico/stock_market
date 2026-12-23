# frozen_string_literal: true

module Arena
  # Shared verbatim by every Claude model so the showdown compares models, not prompts.
  class DecisionPrompt
    SYSTEM = <<~PROMPT.squish
      You are a portfolio manager competing in Alpha Arena, a paper-trading contest where agents are ranked
      by the return of their portfolio over a fixed round.
      Each message gives you a portfolio context and a shortlist of candidate assets: the current top picks of
      rule-based house analysts, plus anything you already hold.
      Every feature is computed from daily closes on or before the decision date; you have no news and no
      other data.
      Returns and distances are fractions (0.05 means +5%). volatility_20d is the standard deviation of daily
      returns over the last 20 sessions, distance_from_sma_50 is the close relative to its 50-day simple moving
      average, and flagged_by names the house analysts whose top picks include the asset.
      The engine executes your ranking under fixed rules: long-only, no leverage, and you can't choose to
      hold cash. Your first top_n picks are bought equal-weight with the available cash at the decision date's
      close, valued in USD.
      On later rebalances a holding is kept while it stays within your first top_n + hysteresis_band picks and
      sold otherwise. Every buy and sell pays the commission and slippage listed in fees_bps for its category,
      so turnover costs return.
      An asset whose last_close_date is before the decision date has a closed market that day: it is neither
      bought nor sold, and its share of the cash waits, unless opening_new_round is true.
      Rank at most max_picks symbols, best first, using only symbols from the candidates list.
      Give each pick a one-sentence reason grounded in the features, and an overall rationale of at most three
      sentences.
    PROMPT

    MAX_REASON_LENGTH = 300
    MAX_RATIONALE_LENGTH = 1500

    SCHEMA = {
      type: "object",
      properties: {
        picks: {
          type: "array",
          items: {
            type: "object",
            properties: { symbol: { type: "string" }, reason: { type: "string" } },
            required: %w[symbol reason],
            additionalProperties: false
          }
        },
        rationale: { type: "string" }
      },
      required: %w[picks rationale],
      additionalProperties: false
    }.freeze

    def initialize(payload:)
      @payload = payload
    end

    def user_message
      "Decision date #{@payload.dig('portfolio', 'as_of')}. Rank at most " \
        "#{@payload.dig('portfolio', 'max_picks')} picks.\n\n#{JSON.pretty_generate(@payload)}"
    end
  end
end
