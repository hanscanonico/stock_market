# frozen_string_literal: true

require "csv"

module Arena
  # Every purchase made in some rounds as a CSV file, the oldest first, with the reason the model gave that day.
  class PurchaseExportService
    include Callable

    COLUMNS = %w[model model_id round_length round_started_on symbol name bought_on sold_on measured_from measured_to
                 change_pct sp500_change_pct reason].freeze
    FORMULA_START = /\A[=+\-@\t\r]/ # a spreadsheet would run such a text instead of showing it

    EACH = <<~SQL.squish
      SELECT agents.strategy_key, decided.model, rounds.horizon, rounds.started_on, changes.asset_id,
             changes.entry_date, changes.exit_date, changes.measured_from, changes.measured_to,
             ROUND(changes.change, 2)::text, ROUND(changes.benchmark, 2)::text, decided.reason
      FROM changes
      JOIN arena_rounds rounds ON rounds.id = changes.arena_round_id
      JOIN arena_agents agents ON agents.id = rounds.arena_agent_id
      LEFT JOIN LATERAL (
        SELECT decisions.model, pick->>'reason' AS reason
        FROM arena_decisions decisions, jsonb_array_elements(decisions.picks) pick
        WHERE decisions.arena_agent_id = agents.id AND decisions.as_of = changes.entry_date
          AND decisions.status = 'succeeded' AND (pick->>'asset_id')::bigint = changes.asset_id
        LIMIT 1
      ) decided ON TRUE
      ORDER BY changes.entry_date, agents.strategy_key, rounds.id, changes.asset_id
    SQL

    def initialize(round_ids:)
      @changes = PurchaseChanges.new(round_ids: round_ids)
    end

    def call
      CSV.generate do |csv|
        csv << COLUMNS
        purchases.each { |values| csv << line(*values) }
      end
    end

    private

    def purchases
      @purchases ||= @changes.rows(EACH)
    end

    def line(strategy_key, model_id, horizon, started_on, asset_id, *measures, reason)
      asset = assets.fetch(asset_id)
      [StrategyRegistry.label_for(strategy_key), model_id, horizon, started_on, asset.symbol, asset.processed_name,
       *measures, as_text(reason)]
    end

    def as_text(reason)
      reason&.match?(FORMULA_START) ? "'#{reason}" : reason
    end

    def assets
      @assets ||= Asset.where(id: purchases.pluck(4).uniq).index_by(&:id)
    end
  end
end
