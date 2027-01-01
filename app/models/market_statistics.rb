# frozen_string_literal: true

# The pages of figures, by group: each path with the scope of its texts.
module MarketStatistics
  GROUPS = {
    rankings: {
      "/movers" => "movers",
      "/best-performing-stocks" => "performers",
      "/most-volatile-stocks" => "volatilities",
      "/stocks-up-every-year" => "yearly_runs",
      "/biggest-stock-moves" => "stock_moves",
      "/largest-etfs" => "largest_etfs",
      "/etfs" => "etf_groups",
      "/sp-500-sectors" => "sectors",
      "/stocks" => "stock_groups",
      "/cac-40-stocks" => "cac40_stocks",
      "/us-stocks-in-euros" => "currency_returns"
    },
    returns: {
      "/markets-today" => "current_markets",
      "/markets" => "markets",
      "/index-statistics" => "statistics",
      "/sp-500-in-euros" => "currency_years",
      "/holding-periods" => "holding_periods",
      "/stock-picks-race" => "stock_picks_races",
      "/chatgpt-stock-picks" => "ai_stock_picks",
      "/dogs-of-the-dow" => "dogs_of_the_dow",
      "/monthly-investing-results" => "monthly_plans",
      "/monthly-investing-day" => "purchase_days",
      "/next-year-returns" => "next_years",
      "/after-an-ipo" => "ipos",
      "/joining-the-sp-500" => "sp500_joins",
      "/wall-street-forecasts" => "wall_street_forecasts"
    },
    calendar: {
      "/returns-by-month" => "calendar_months",
      "/returns-by-quarter" => "quarters",
      "/sell-in-may" => "half_years",
      "/returns-by-weekday" => "weekdays",
      "/stock-market-holidays" => "market_holidays",
      "/overnight-returns" => "overnight_returns",
      "/turn-of-the-month" => "month_turns",
      "/do-patterns-last" => "famous_patterns",
      "/january-barometer" => "january_barometers",
      "/january-effect" => "january_effects"
    },
    events: {
      "/market-dates" => "market_dates",
      "/fed-decision-days" => "fed_decisions",
      "/fed-rate-cycles" => "fed_rate_cycles",
      "/ecb-decision-days" => "ecb_decisions",
      "/triple-witching-days" => "witching_days",
      "/clock-changes" => "clock_changes",
      "/presidential-cycle" => "presidential_cycles",
      "/stocks-by-president" => "presidents",
      "/stocks-by-fed-chair" => "fed_chairs",
      "/cac-40-elections" => "elections",
      "/super-bowl-indicator" => "super_bowls",
      "/stock-splits" => "stock_splits",
      "/stocks-after-wars-and-attacks" => "wars_and_attacks"
    },
    falls: {
      "/bear-markets" => "bear_markets",
      "/stock-market-corrections" => "corrections",
      "/intra-year-declines" => "yearly_falls",
      "/when-stocks-fall" => "stock_falls"
    },
    records: {
      "/record-highs" => "record_highs",
      "/market-milestones" => "milestones",
      "/golden-death-crosses" => "average_crosses",
      "/latest-sessions" => "latest_sessions",
      "/best-and-worst-days" => "extremes",
      "/winning-and-losing-streaks" => "streaks",
      "/big-daily-moves" => "daily_moves",
      "/what-happened-next" => "market_events",
      "/then-and-now" => "then_and_now"
    }
  }.freeze

  PAGES = GROUPS.values.reduce(:merge).freeze

  def self.name_of(scope) = I18n.t("#{scope}.nav", default: :"nav.#{scope}")
  def self.description_of(scope) = I18n.t("market_statistics.pages.#{scope}")
end
