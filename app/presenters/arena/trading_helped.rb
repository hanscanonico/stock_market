# frozen_string_literal: true

module Arena
  # Whether the trades after the first day helped some agents' finished rounds, by model version, and how sure that is
  # from redrawing the days the rounds started on (docs/adr/0061-first-purchases-kept.md).
  class TradingHelped
    ENOUGH_ROUNDS = LeaderboardPage::MIN_SETTLED_ROUNDS
    # Under it, leaving one day out leaves too few to test anything (docs/adr/0061-first-purchases-kept.md).
    ENOUGH_DAYS = 6
    DRAWS = 2_000
    SEED = 1
    # Of the draws, the share left out at each end of the range.
    TAIL = 0.05

    # +rounds+ are those with a kept value, +kept+ the first purchases of those that traded after their first day.
    Row = Data.define(:model, :rounds, :kept) do
      def traded_later = kept.size
      def enough? = traded_later >= ENOUGH_ROUNDS
      def traded_pct = average(kept.map { |purchases| purchases.round.return_pct })
      def kept_pct = average(kept.map(&:return_pct))
      def helped = kept.count { |purchases| purchases.gap.positive? }

      private

      def average(values) = (values.sum / values.size if values.any?)
    end

    # +mean+ is the average gap in points; +low+ and +high+ hold 9 draws in 10 of it.
    Verdict = Data.define(:kind, :mean, :low, :high, :days, :rounds)

    # A round counts for the model that opened it, as on its agent's page.
    def self.build(rounds:)
      models = rounds.select(&:kept_value).group_by(&:arena_agent_id).reduce({}) do |found, (agent_id, played)|
        found.merge(Decision.where(arena_agent_id: agent_id).models_of(played))
      end
      new(models: models)
    end

    # +models+: { round => the model that opened it }.
    def initialize(models:)
      @models = models
    end

    delegate :any?, to: :rows

    def rows
      @rows ||= begin
        kept = FirstPurchases.of(@models.keys)
        @models.keys.group_by { |round| @models.fetch(round) }
               .sort_by { |model, _| ClaudeModelOrder.of(model) }
               .map { |model, rounds| Row.new(model: model, rounds: rounds, kept: kept.values_at(*rounds).compact) }
      end
    end

    # The versions with enough rounds together; a newer one may trade differently.
    def total
      return @total if defined?(@total)

      @total = (Row.new(model: nil, rounds: ready.flat_map(&:rounds), kept: ready.flat_map(&:kept)) if ready.size > 1)
    end

    def ready = split.first
    def too_new = split.last

    def verdict
      @verdict ||= begin
        kept = ready.flat_map(&:kept)
        if kept.empty?
          Verdict.new(kind: :too_early, mean: nil, low: nil, high: nil, days: 0, rounds: rows.sum(&:traded_later))
        else
          measured(kept)
        end
      end
    end

    private

    def split = @split ||= rows.partition(&:enough?)

    # In a set order, so that the same rounds draw the same range.
    def measured(kept)
      kept = kept.sort_by { |purchases| [purchases.round.started_on, purchases.round.id] }
      gaps = kept.map(&:gap)
      days = kept.group_by { |purchases| purchases.round.started_on }.values.map { |day| day.map(&:gap) }
      low, high = range(days)
      Verdict.new(kind: robust_kind(days, kind(low, high)), mean: gaps.sum / gaps.size, low: low, high: high,
                  days: days.size, rounds: gaps.size)
    end

    def kind(low, high)
      if high.round(1).negative? then :cost
      elsif low.round(1).positive? then :helped
      else :unclear
      end
    end

    # Likely only if it holds with any one starting day left out.
    def robust_kind(days, found)
      return found if found == :unclear
      return :unclear if days.size < ENOUGH_DAYS

      held = days.each_index.all? { |out| kind(*range(days.reject.with_index { |_, i| i == out })) == found }
      held ? found : :unclear
    end

    # Rounds that share days rise and fall together, so the days are redrawn with replacement, not the rounds.
    def range(days)
      random = Random.new(SEED)
      totals = days.map { |gaps| [gaps.sum.to_f, gaps.size] }
      draws = Array.new(DRAWS) do
        drawn = Array.new(totals.size) { totals[random.rand(totals.size)] }
        drawn.sum(&:first) / drawn.sum(&:last)
      end.sort
      [draws[(DRAWS * TAIL).floor], draws[(DRAWS * (1 - TAIL)).ceil - 1]]
    end
  end
end
