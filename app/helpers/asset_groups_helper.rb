# frozen_string_literal: true

module AssetGroupsHelper
  LEADERS = 3

  # "NVDA, TSM, AVGO and 24 more"
  def group_leaders(symbols)
    t("group_returns.leaders", symbols: symbols.first(LEADERS).join(", "), count: symbols.size - LEADERS)
  end
end
