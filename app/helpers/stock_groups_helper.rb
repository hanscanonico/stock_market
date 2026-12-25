# frozen_string_literal: true

module StockGroupsHelper
  LEADERS = 3

  # "NVDA, TSM, AVGO and 24 more"
  def stock_group_leaders(symbols)
    t("stock_groups.leaders", symbols: symbols.first(LEADERS).join(", "), count: symbols.size - LEADERS)
  end
end
