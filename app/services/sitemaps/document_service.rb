# frozen_string_literal: true

require "builder"

module Sitemaps
  class DocumentService
    include Callable

    CACHE_KEY = "sitemap/document"
    CACHE_TTL = 1.day
    SITE_URL = SeoHelper::SITE_URL

    def initialize(fresh: false)
      @fresh = fresh
    end

    def call
      Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_TTL, force: @fresh) { build }
    end

    private

    def build
      builder = Builder::XmlMarkup.new(indent: 2)
      builder.instruct!(:xml, version: "1.0", encoding: "UTF-8")
      builder.urlset(xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9",
                     "xmlns:xhtml": "http://www.w3.org/1999/xhtml") do
        add_localized_urls(builder, "/", priority: "1.0", changefreq: "daily",
                                         lastmod: newest_bar_dates.values.compact.max)
        add_localized_urls(builder, "/movers", priority: "0.8", changefreq: "daily",
                                               lastmod: Assets::MoversService.call.session_date)
        add_performers(builder)
        add_markets(builder)
        add_localized_urls(builder, "/stock-splits", priority: "0.8", changefreq: "daily",
                                                     lastmod: Assets::StockSplitsService.call.session_date)
        add_localized_urls(builder, "/stock-alerts", priority: "0.8", changefreq: "daily",
                                                     lastmod: Indicators::AlertExamplesService.call.session_date)
        add_tools(builder)
        add_ready_screens(builder)
        add_localized_urls(builder, "/pricing", priority: "0.5", changefreq: "monthly")
        add_url(builder, "#{SITE_URL}/about", priority: "0.3", changefreq: "yearly")
        add_localized_urls(builder, "/support", priority: "0.3", changefreq: "yearly")
        add_arena(builder)
        add_articles(builder)
        add_instruments(builder)
        add_comparisons(builder)
      end
      builder.target!
    end

    def add_tools(builder)
      %w[/investment_simulations /alpha-arena/backtests/new /screeners].each do |path|
        add_localized_urls(builder, path, priority: "0.7", changefreq: "weekly")
      end
    end

    def add_performers(builder)
      lastmod = Assets::PerformersService.call.session_date
      add_localized_urls(builder, "/best-performing-stocks", priority: "0.8", changefreq: "daily", lastmod: lastmod)
      finished = Assets::PeriodPerformersService.years.map(&:to_s) +
                 Assets::PeriodPerformersService.months.map { |month| month.strftime("%Y/%m") }
      finished.each do |period|
        add_localized_urls(builder, "/best-performing-stocks/#{period}", priority: "0.7", changefreq: "daily",
                                                                         lastmod: lastmod)
      end
      add_localized_urls(builder, "/cac-40-stocks", priority: "0.8", changefreq: "daily",
                                                    lastmod: Cac40Stocks::IndexPage.build.session_date)
      Cac40Stocks::MonthPage.months.each do |month|
        add_localized_urls(builder, "/cac-40-stocks/#{month.strftime('%Y/%m')}", priority: "0.6", changefreq: "monthly")
      end
      add_localized_urls(builder, "/largest-etfs", priority: "0.8", changefreq: "daily",
                                                   lastmod: LargestEtfs::IndexPage.build.session_date)
      add_localized_urls(builder, "/most-volatile-stocks", priority: "0.8", changefreq: "daily",
                                                           lastmod: Volatilities::IndexPage.build.last_date)
    end

    def add_markets(builder)
      Markets::PeriodService.years.each do |year|
        groups = Markets::PeriodService.call(dates: Date.new(year).all_year)
        next if groups.empty?

        add_localized_urls(builder, "/markets/#{year}", priority: "0.7", changefreq: "daily",
                                                        lastmod: groups.map(&:last_date).max)
        add_market_months(builder, year)
      end
      add_index_history(builder)
    end

    def add_market_months(builder, year)
      Markets::PeriodService.months.select { |month| month.year == year }.each do |month|
        add_localized_urls(builder, "/markets/#{month.strftime('%Y/%m')}", priority: "0.6", changefreq: "monthly")
      end
    end

    def add_index_history(builder)
      index_history_pages.each do |path, (page, changefreq)|
        add_localized_urls(builder, path, priority: "0.8", changefreq: changefreq, lastmod: page.build.last_date)
      end
    end

    def index_history_pages
      { "/index-statistics" => [Statistics::IndexPage, "daily"],
        "/holding-periods" => [HoldingPeriods::IndexPage, "monthly"],
        "/monthly-investing-results" => [MonthlyPlans::IndexPage, "daily"],
        "/monthly-investing-day" => [PurchaseDays::IndexPage, "monthly"],
        "/bear-markets" => [BearMarkets::IndexPage, "daily"],
        "/stock-market-corrections" => [Corrections::IndexPage, "daily"],
        "/intra-year-declines" => [YearlyFalls::IndexPage, "daily"],
        "/record-highs" => [RecordHighs::IndexPage, "daily"],
        "/market-milestones" => [Milestones::IndexPage, "daily"],
        "/latest-sessions" => [LatestSessions::IndexPage, "daily"],
        "/best-and-worst-days" => [Extremes::IndexPage, "daily"],
        "/winning-and-losing-streaks" => [Streaks::IndexPage, "daily"],
        "/big-daily-moves" => [DailyMoves::IndexPage, "daily"],
        "/returns-by-month" => [CalendarMonths::IndexPage, "monthly"],
        "/returns-by-quarter" => [Quarters::IndexPage, "daily"],
        "/sell-in-may" => [HalfYears::IndexPage, "daily"],
        "/returns-by-weekday" => [Weekdays::IndexPage, "daily"],
        "/next-year-returns" => [NextYears::IndexPage, "daily"],
        "/january-barometer" => [JanuaryBarometers::IndexPage, "daily"],
        "/super-bowl-indicator" => [SuperBowls::IndexPage, "daily"],
        "/presidential-cycle" => [PresidentialCycles::IndexPage, "daily"],
        "/stocks-by-president" => [Presidents::IndexPage, "daily"],
        "/cac-40-elections" => [Elections::IndexPage, "daily"],
        "/when-stocks-fall" => [StockFalls::IndexPage, "monthly"] }
    end

    def add_ready_screens(builder)
      session_date = Screeners::ReadyScreensService.call.session_date
      Screeners::ReadyScreen::ALL.each do |screen|
        add_localized_urls(builder, "/screeners/#{screen.slug}", priority: "0.8", changefreq: "daily",
                                                                 lastmod: session_date)
      end
    end

    def add_arena(builder)
      agents = Arena::Agent.active.listed.pluck(:id, :slug)
      change_dates = Arena::Snapshot.last_change_dates(agents.map(&:first))

      add_localized_urls(builder, "/alpha-arena", priority: "0.8", changefreq: "daily",
                                                  lastmod: change_dates.values.max)
      add_localized_urls(builder, "/alpha-arena/claude", priority: "0.8", changefreq: "daily",
                                                         lastmod: change_dates.values.max)
      add_localized_urls(builder, "/alpha-arena/results", priority: "0.7", changefreq: "weekly",
                                                          lastmod: Arena::Snapshot.last_settlement_date)
      add_arena_rounds(builder)
      add_arena_examples(builder)
      add_arena_studies(builder)
      agents.each do |id, slug|
        add_localized_urls(builder, "/alpha-arena/#{slug}", priority: "0.6", changefreq: "daily",
                                                            lastmod: change_dates[id])
      end
    end

    def add_arena_rounds(builder)
      Arena::FinishedRound.closing_dates.each do |(horizon, ends_on), date|
        add_localized_urls(builder, "/alpha-arena/results/#{horizon.dasherize}/#{ends_on.iso8601}",
                           priority: "0.5", changefreq: "yearly", lastmod: date)
      end
    end

    def add_arena_examples(builder)
      dates = Arena::Backtest.where.not(example_key: nil).status_succeeded
                             .pluck(:example_key, :example_symbol, :data_through).to_h { |*key, date| [key, date] }
      return if dates.empty?

      add_localized_urls(builder, "/alpha-arena/examples", priority: "0.7", changefreq: "weekly",
                                                           lastmod: dates.values.max)
      Arena::Example.all.select { |example| dates.key?(example.key.values) }.each do |example|
        path = "/alpha-arena/examples/#{example.path_params.values.compact.join('/')}"
        add_localized_urls(builder, path, priority: example.symbol ? "0.5" : "0.7", changefreq: "weekly",
                                          lastmod: dates[example.key.values])
      end
    end

    def add_arena_studies(builder)
      { "stop-loss" => Arena::StopLossPage.build,
        "indicator-settings" => Arena::IndicatorSettingsPage.build }.compact.each do |path, page|
        add_localized_urls(builder, "/alpha-arena/#{path}", priority: "0.7", changefreq: "weekly",
                                                            lastmod: page.data_through)
      end
    end

    def add_articles(builder)
      articles = Article.all
      add_localized_urls(builder, "/articles", priority: "0.8", changefreq: "weekly",
                                               lastmod: articles.map(&:updated_on).max)
      articles.each do |article|
        add_url_cluster(builder, article.alternate_urls, priority: "0.7", changefreq: "monthly",
                                                         lastmod: article.updated_on)
      end
    end

    def add_instruments(builder)
      newest_bar_dates.each do |symbol, date|
        path = "/instruments/#{UrlPathEncoding.encode_path_segment(symbol)}"
        add_localized_urls(builder, path, priority: "0.6", changefreq: "weekly", lastmod: date)
      end
    end

    def add_comparisons(builder)
      end_dates = Comparisons::Pair::POPULAR.index_with { |pair| newest_bar_dates.values_at(*pair.symbols) }
                                            .select { |_pair, dates| dates.all? }.transform_values(&:min)
      add_localized_urls(builder, "/compare", priority: "0.6", changefreq: "weekly", lastmod: end_dates.values.max)
      end_dates.each do |pair, date|
        add_localized_urls(builder, "/compare/#{pair.slug}", priority: "0.6", changefreq: "daily", lastmod: date)
      end
    end

    def newest_bar_dates
      @newest_bar_dates ||= Asset.newest_bar_dates_by_symbol
    end

    def add_localized_urls(builder, path, priority:, changefreq:, lastmod: nil)
      add_url_cluster(builder, LocalizedPath.alternates(path, SITE_URL), priority:, changefreq:, lastmod:)
    end

    def add_url_cluster(builder, alternates, priority:, changefreq:, lastmod: nil)
      I18n.available_locales.each do |locale|
        add_url(builder, alternates.fetch(locale.to_s), priority:, changefreq:, lastmod:, alternates:)
      end
    end

    def add_url(builder, loc, priority:, changefreq:, lastmod: nil, alternates: {})
      builder.url do
        builder.loc(loc)
        alternates.each { |hreflang, href| builder.tag!("xhtml:link", rel: "alternate", hreflang:, href:) }
        builder.lastmod(lastmod.iso8601) if lastmod
        builder.changefreq(changefreq)
        builder.priority(priority)
      end
    end
  end
end
