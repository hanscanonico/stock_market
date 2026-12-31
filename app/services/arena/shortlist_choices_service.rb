# frozen_string_literal: true

module Arena
  # How often each house analyst's names were offered to some agents' succeeded decisions, and ranked among their
  # first top_n, by model. Names an agent already held are not offers.
  class ShortlistChoicesService
    include Callable
    include CachedRead

    RISING = %w[momentum_5d bollinger_breakout].freeze
    FALLING = %w[dog_of_week oversold_rsi].freeze

    # A name two analysts offered counts for both.
    Offer = Data.define(:model, :analyst, :offered, :chosen)
    Total = Data.define(:model, :decisions, :chosen, :rising, :falling, :since)
    Result = Data.define(:offers, :totals)

    BY_ANALYST = <<~SQL.squish
      SELECT decisions.model, analyst, COUNT(*), COUNT(*) FILTER (WHERE offers.chosen)
      FROM arena_offers offers
      JOIN arena_decisions decisions ON decisions.id = offers.arena_decision_id
      CROSS JOIN LATERAL unnest(offers.analysts) AS analyst
      WHERE decisions.arena_agent_id IN (:agent_ids) AND decisions.status = 'succeeded'
      GROUP BY decisions.model, analyst
    SQL

    BY_MODEL = <<~SQL.squish
      SELECT decisions.model, COUNT(DISTINCT decisions.id), COUNT(offers.id) FILTER (WHERE offers.chosen),
             COUNT(offers.id) FILTER (WHERE offers.chosen AND offers.analysts && ARRAY[:rising]::varchar[]),
             COUNT(offers.id) FILTER (WHERE offers.chosen AND offers.analysts && ARRAY[:falling]::varchar[]),
             MIN(decisions.as_of)
      FROM arena_decisions decisions
      LEFT JOIN arena_offers offers ON offers.arena_decision_id = decisions.id
      WHERE decisions.arena_agent_id IN (:agent_ids) AND decisions.status = 'succeeded'
      GROUP BY decisions.model
    SQL

    def initialize(agent_ids:)
      @agent_ids = agent_ids
    end

    def call
      newest = Decision.where(arena_agent_id: @agent_ids).maximum(:id)
      cache_read("arena/shortlist_choices", newest, @agent_ids.sort) do
        Result.new(offers: rows(BY_ANALYST).map { |values| Offer.new(*values) },
                   totals: rows(BY_MODEL).map { |values| Total.new(*values) })
      end
    end

    private

    def rows(sql)
      Decision.connection.select_rows(
        Decision.sanitize_sql([sql, { agent_ids: @agent_ids, rising: RISING, falling: FALLING }])
      )
    end
  end
end
