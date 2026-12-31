# frozen_string_literal: true

module Arena
  # The last years that a test kept for the end, until its author runs its rules on them once
  # (docs/adr/0056-versions-tried.md). Any result on them that the author saw first marks them as seen.
  class KeptYears
    def self.of(backtest)
      if backtest.kept_until then new(backtest)
      elsif backtest.kept_for_id then new(Backtest.without_series.find(backtest.kept_for_id), shown_here: true)
      end
    end

    attr_reader :kept

    def initialize(kept, shown_here: false)
      @kept = kept
      @shown_here = shown_here
    end

    def shown_here? = @shown_here
    def from = kept.ends_on + 1
    def to = kept.kept_until
    def years = Backtest::KEPT_YEARS
    def waiting? = !shown_here? && shown.nil?
    # The test that kept them, or the run on them.
    def other = shown_here? ? kept : shown

    def shown
      return @shown if defined?(@shown)

      @shown = Backtest.reusable.without_series.where(kept_for: kept).order(:created_at).last
    end

    # When another of the author's results on the same assets first covered those years. Nil while none has.
    def seen_on
      return @seen_on if defined?(@seen_on)

      @seen_on = on_same_assets.filter_map(&:finished_at).min
    end

    # Seen before the button showed them, or before it was pressed: they no longer test the rules on unseen prices.
    def seen_before? = seen_on.present? && (shown.nil? || seen_on < shown.created_at)

    private

    # A list matches the same list; without one, a whole category matches only itself.
    def on_same_assets
      covering = Backtest.status_succeeded.where(user_id: kept.user_id, traded_symbols: kept.traded_symbols)
                         .where(starts_on: ..to, ends_on: from..).where.not(id: shown&.id)
                         .select(:id, :strategy_key, :config, :finished_at)
      return covering if kept.traded_symbols

      covering.select { it.universe_category == kept.universe_category }
    end
  end
end
