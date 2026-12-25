# frozen_string_literal: true

module Assets
  # The assets in the order of the money that changed hands on the day of their last close.
  module MostTraded
    extend ActiveSupport::Concern

    # The volumes of the others don't add up to money: the figure below only ranks what a search finds.
    MEASURED = %w[stock etf crypto].freeze
    LAST_BARS = <<~SQL.squish
      LEFT JOIN asset_values AS last_bars
      ON last_bars.asset_id = assets.id AND last_bars.date = assets.current_price_date
    SQL
    # An index counts the shares of its members, a crypto counts dollars, and a futures contract is for many units.
    MONEY_TRADED = <<~SQL.squish
      last_bars.volume * CASE assets.assetable_type
        WHEN 'Assets::Index' THEN 1 WHEN 'Assets::Crypto' THEN 1 WHEN 'Assets::Commodity' THEN last_bars.close * 1000
        ELSE last_bars.close END
    SQL

    included do
      # The assets of other categories than +ranked+ come after them, in no order.
      scope :most_traded_first, lambda { |ranked: Asset::CATEGORIES|
        still_traded = arel_table[:current_price_date].gteq(stale_cutoff)
        types = ranked.map { |category| model_class_for_category(category).name }
        money = sanitize_sql(["CASE WHEN assets.assetable_type IN (?) THEN #{MONEY_TRADED} END DESC NULLS LAST", types])
        joins(LAST_BARS).reorder(still_traded.desc.nulls_last, Arel.sql(money))
      }
    end

    class_methods do
      def in_search_order = most_traded_first.order(:symbol)

      # Of those MEASURED: { id => money of the day of the last close }, each in its own currency.
      def money_traded = by_type(MEASURED).joins(LAST_BARS).pluck(:id, Arel.sql(MONEY_TRADED)).to_h
    end
  end
end
