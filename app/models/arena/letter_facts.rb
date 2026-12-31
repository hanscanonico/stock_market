# frozen_string_literal: true

module Arena
  # What a Claude model's letter on a monthly round is written from: the figures of the site's own sentences, in
  # English and in French, and for its best and worst purchases the reasons it gave when it bought them.
  class LetterFacts
    MAX_REASONS = 3
    LOCALES = %w[en fr].freeze

    def initialize(round, purchases:)
      @round = round
      @purchases = purchases
    end

    def to_h
      { "agent" => @round.agent.name, "month" => texts { helpers.month_and_year(@round.ends_on) },
        "figures" => figures, "purchases" => purchases }
    end

    private

    def helpers = ApplicationController.helpers

    def figures
      { "return" => texts { helpers.arena_pct(@round.return_pct) },
        "sp500_return" => (texts { helpers.arena_pct(benchmark) } if benchmark),
        "return_without_best" => (texts { helpers.arena_pct(without_best) } if without_best) }.compact
    end

    def without_best = @purchases.return_without_best_pct

    def benchmark = @round.benchmark_return_pct

    def roles = { "best" => @purchases.best, "worst" => @purchases.worst }.uniq { |_, purchase| purchase }

    def purchases
      roles.map do |role, buy|
        { "role" => role, "symbol" => buy.asset.symbol, "name" => texts { buy.asset.processed_name },
          "result" => texts { helpers.arena_signed_money(buy.result) },
          "outcome" => buy.result.negative? ? "lost money" : "made money", "held_at_the_end" => buy.held,
          "reasons" => reasons(buy.asset) }
      end
    end

    def reasons(asset)
      decisions.flat_map { |decision| decision.picks.select { it["asset_id"] == asset.id }.pluck("reason") }
               .compact.uniq.first(MAX_REASONS)
    end

    def decisions
      @decisions ||= @round.agent.decisions.status_succeeded.where(as_of: @round.days).order(:as_of).to_a
    end

    def texts(&) = LOCALES.index_with { |locale| I18n.with_locale(locale, &) }
  end
end
