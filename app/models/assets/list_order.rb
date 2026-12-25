# frozen_string_literal: true

module Assets
  class ListOrder
    DIRECTIONS = { "rises" => :desc, "falls" => :asc }.freeze
    CHOICES = [nil, *DIRECTIONS.keys, "name"].freeze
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

    def initialize(sort, category: "all", query: nil)
      @sort = sort if CHOICES.include?(sort)
      @category = category
      @query = query
    end

    def name = sort || default

    def default
      return "closest" if @query

      @category == "all" || MostTraded::MEASURED.include?(@category) ? "most_traded" : "main"
    end

    def by_change? = DIRECTIONS.key?(sort)

    def apply(listed)
      return QuickSearch.new(@query, among: listed).all if name == "closest"

      found = listed.search(@query)
      return by_change(found) if by_change?

      sort ? found.sort_by { |asset| Asset.fold_name(asset.common_name) } : main_ones_first(found)
    end

    private

    def by_change(assets)
      change = Arel.sql(SHOWN_CHANGE).public_send(DIRECTIONS.fetch(sort)).nulls_last
      assets.joins(SESSIONS).reorder(Arel.sql(Asset.sanitize_sql([RANKED_LAST, UsSession::MIN_PRICE])), change, :symbol)
    end

    def main_ones_first(assets)
      assets.most_traded_first(ranked: MostTraded::MEASURED)
            .in_order_of(:symbol, MainMarkets::SYMBOLS, filter: false).order(:symbol)
    end
  end
end
