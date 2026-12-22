# frozen_string_literal: true

module Assets
  class ListOrder
    DIRECTIONS = { "rises" => :desc, "falls" => :asc }.freeze
    # The date most assets of a category share, because a few are always ahead or behind.
    SESSIONS = <<~SQL.squish
      LEFT JOIN (
        SELECT assetable_type, MODE() WITHIN GROUP (ORDER BY current_price_date DESC)
        FROM assets GROUP BY assetable_type
      ) AS sessions (category, date) ON sessions.category = assets.assetable_type
    SQL
    RANKED_LAST = "daily_change_percent IS NULL OR current_price_date < sessions.date " \
                  "OR (assetable_type = 'Assets::Stock' AND assets.currency = 'USD' AND current_price < ?)"

    # The figure each row shows: keep in sync with Asset#daily_change.
    SHOWN_CHANGE = <<~SQL.squish
      CASE WHEN assetable_type = 'Assets::InterestRate' THEN (
        SELECT close - LEAD(close) OVER (ORDER BY date DESC)
        FROM asset_values WHERE asset_id = assets.id ORDER BY date DESC LIMIT 1
      ) ELSE daily_change_percent END
    SQL

    attr_reader :sort

    def initialize(sort)
      @sort = sort if DIRECTIONS.key?(sort)
    end

    def apply(assets)
      return assets.order(:symbol) unless sort

      change = Arel.sql(SHOWN_CHANGE).public_send(DIRECTIONS.fetch(sort)).nulls_last
      assets.joins(SESSIONS).reorder(Arel.sql(Asset.sanitize_sql([RANKED_LAST, UsSession::MIN_PRICE])), change, :symbol)
    end

    def next_sort = sort == "rises" ? "falls" : "rises"
  end
end
