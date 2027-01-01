# frozen_string_literal: true

module Sitemaps
  # Each path, the page that knows its last date, and how often that date changes.
  module HistoryPages
    BY_PATH = {
      "/index-statistics" => [Statistics::IndexPage, "daily"],
      "/sp-500-sectors" => [Sectors::IndexPage, "daily"],
      "/holding-periods" => [HoldingPeriods::IndexPage, "monthly"],
      "/monthly-investing-results" => [MonthlyPlans::IndexPage, "daily"],
      "/monthly-investing-day" => [PurchaseDays::IndexPage, "monthly"],
      "/bear-markets" => [BearMarkets::IndexPage, "daily"],
      "/stock-market-corrections" => [Corrections::IndexPage, "daily"],
      "/intra-year-declines" => [YearlyFalls::IndexPage, "daily"],
      "/golden-death-crosses" => [AverageCrosses::IndexPage, "daily"],
      "/record-highs" => [RecordHighs::IndexPage, "daily"],
      "/market-milestones" => [Milestones::IndexPage, "daily"],
      "/latest-sessions" => [LatestSessions::IndexPage, "daily"],
      "/best-and-worst-days" => [Extremes::IndexPage, "daily"],
      "/winning-and-losing-streaks" => [Streaks::IndexPage, "daily"],
      "/big-daily-moves" => [DailyMoves::IndexPage, "daily"],
      "/returns-by-month" => [CalendarMonths::IndexPage, "daily"],
      "/returns-by-quarter" => [Quarters::IndexPage, "daily"],
      "/sell-in-may" => [HalfYears::IndexPage, "daily"],
      "/returns-by-weekday" => [Weekdays::IndexPage, "daily"],
      "/overnight-returns" => [OvernightReturns::IndexPage, "daily"],
      "/turn-of-the-month" => [MonthTurns::IndexPage, "daily"],
      "/do-patterns-last" => [FamousPatterns::IndexPage, "daily"],
      "/next-year-returns" => [NextYears::IndexPage, "daily"],
      "/wall-street-forecasts" => [WallStreetForecasts::IndexPage, "daily"],
      "/stock-picks-race" => [StockPicksRaces::ShowPage, "daily"],
      "/chatgpt-stock-picks" => [AiStockPicks::IndexPage, "daily"],
      "/january-barometer" => [JanuaryBarometers::IndexPage, "daily"],
      "/january-effect" => [JanuaryEffects::IndexPage, "daily"],
      "/triple-witching-days" => [WitchingDays::IndexPage, "daily"],
      "/clock-changes" => [ClockChanges::IndexPage, "daily"],
      "/stock-market-holidays" => [MarketHolidays::IndexPage, "daily"],
      "/super-bowl-indicator" => [SuperBowls::IndexPage, "daily"],
      "/dogs-of-the-dow" => [DogsOfTheDow::IndexPage, "daily"],
      "/after-an-ipo" => [Ipos::IndexPage, "daily"],
      "/stocks-after-wars-and-attacks" => [WarsAndAttacks::IndexPage, "daily"],
      "/fed-rate-cycles" => [FedRateCycles::IndexPage, "daily"],
      "/joining-the-sp-500" => [Sp500Joins::IndexPage, "daily"],
      "/presidential-cycle" => [PresidentialCycles::IndexPage, "daily"],
      "/stocks-by-president" => [Presidents::IndexPage, "daily"],
      "/stocks-by-fed-chair" => [FedChairs::IndexPage, "daily"],
      "/cac-40-elections" => [Elections::IndexPage, "daily"],
      "/fed-decision-days" => [FedDecisions::IndexPage, "daily"],
      "/ecb-decision-days" => [EcbDecisions::IndexPage, "daily"],
      "/when-stocks-fall" => [StockFalls::IndexPage, "monthly"]
    }.freeze

    class << self
      # { path => what the sitemap says of it }
      def entries(newest_bar_dates)
        histories.merge(asset_groups("/stocks", StockGroup, newest_bar_dates),
                        asset_groups("/etfs", EtfGroup, newest_bar_dates),
                        currency_years(newest_bar_dates),
                        of_assets("best-and-worst-days", RecordDays.all, newest_bar_dates),
                        of_assets("drawdowns", Drawdowns::ShowPage.stocks, newest_bar_dates),
                        other_races)
      end

      private

      def histories
        BY_PATH.transform_values do |(page, changefreq)|
          { priority: "0.8", changefreq: changefreq, lastmod: page.build.last_date }
        end
      end

      def other_races
        (StockPicksRaces.years - [StockPicksRaces.current_year]).to_h do |year|
          ["/stock-picks-race/#{year}", { priority: "0.7", changefreq: "daily",
                                          lastmod: StockPicksRaces::ShowPage.build(year: year).last_date }]
        end
      end

      def asset_groups(path, groups, newest_bar_dates)
        dates = groups.all.to_h do |group|
          ["#{path}/#{group.slug}", newest_bar_dates.values_at(*group.symbols).compact.max]
        end.compact
        { path => dates.values.max, **dates }.transform_values do |date|
          { priority: "0.8", changefreq: "daily", lastmod: date }
        end
      end

      def currency_years(newest_bar_dates)
        CurrencyYears::Page::CURRENCIES.keys.to_h do |currency|
          ["/sp-500-in-#{currency}", { priority: "0.8", changefreq: "daily",
                                       lastmod: newest_bar_dates[CurrencyYears::Page::INDEX] }]
        end
      end

      def of_assets(path, assets, newest_bar_dates)
        dates = newest_bar_dates.slice(*assets.map(&:symbol)).compact
        dates.to_h do |symbol, date|
          ["/#{path}/#{symbol}", { priority: "0.7", changefreq: "weekly", lastmod: date }]
        end
      end
    end
  end
end
