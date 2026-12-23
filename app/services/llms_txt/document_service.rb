# frozen_string_literal: true

module LlmsTxt
  # Follows https://llmstxt.org: an H1, a blockquote summary, then H2 sections of markdown links.
  class DocumentService
    include Callable

    LOCALE = :en
    SITE_URL = SeoHelper::SITE_URL
    SECTIONS = {
      "/instruments" => "seo.instruments",
      "/movers" => "seo.movers",
      "/best-performing-stocks" => "performers.llms_txt",
      "/most-volatile-stocks" => "volatilities.llms_txt",
      "/biggest-stock-moves" => "stock_moves.llms_txt",
      "/markets" => "markets.llms_txt",
      "/cac-40-stocks" => "cac40_stocks.llms_txt",
      "/largest-etfs" => "largest_etfs.llms_txt",
      "/index-statistics" => "statistics.llms_txt",
      "/holding-periods" => "holding_periods.llms_txt",
      "/monthly-investing-results" => "monthly_plans.llms_txt",
      "/monthly-investing-day" => "purchase_days.llms_txt",
      "/bear-markets" => "bear_markets.llms_txt",
      "/stock-market-corrections" => "corrections.llms_txt",
      "/intra-year-declines" => "yearly_falls.llms_txt",
      "/golden-death-crosses" => "average_crosses.llms_txt",
      "/record-highs" => "record_highs.llms_txt",
      "/market-milestones" => "milestones.llms_txt",
      "/latest-sessions" => "latest_sessions.llms_txt",
      "/best-and-worst-days" => "extremes.llms_txt",
      "/winning-and-losing-streaks" => "streaks.llms_txt",
      "/big-daily-moves" => "daily_moves.llms_txt",
      "/returns-by-month" => "calendar_months.llms_txt",
      "/returns-by-quarter" => "quarters.llms_txt",
      "/sell-in-may" => "half_years.llms_txt",
      "/returns-by-weekday" => "weekdays.llms_txt",
      "/turn-of-the-month" => "month_turns.llms_txt",
      "/next-year-returns" => "next_years.llms_txt",
      "/january-barometer" => "january_barometers.llms_txt",
      "/january-effect" => "january_effects.llms_txt",
      "/triple-witching-days" => "witching_days.llms_txt",
      "/clock-changes" => "clock_changes.llms_txt",
      "/super-bowl-indicator" => "super_bowls.llms_txt",
      "/presidential-cycle" => "presidential_cycles.llms_txt",
      "/stocks-by-president" => "presidents.llms_txt",
      "/cac-40-elections" => "elections.llms_txt",
      "/fed-decision-days" => "fed_decisions.llms_txt",
      "/ecb-decision-days" => "ecb_decisions.llms_txt",
      "/when-stocks-fall" => "stock_falls.llms_txt",
      "/stock-splits" => "stock_splits.llms_txt",
      "/compare" => "seo.compare",
      "/stock-alerts" => "stock_alerts.llms_txt",
      "/market-dates" => "market_dates.llms_txt",
      "/screeners" => "seo.screener",
      "/screeners/oversold-stocks" => "seo.oversold",
      "/screeners/overbought-stocks" => "seo.overbought",
      "/investment_simulations" => "seo.investment_simulation",
      "/alpha-arena" => "seo.alpha_arena",
      "/alpha-arena/claude" => "arena.claude.seo",
      "/alpha-arena/results" => "arena.results.seo",
      "/alpha-arena/examples" => "arena.examples.seo",
      "/alpha-arena/best-strategy" => "arena.best_strategy.llms_txt",
      "/alpha-arena/win-rate" => "arena.win_rate.llms_txt",
      "/alpha-arena/signals" => "arena.signals.llms_txt",
      "/alpha-arena/market-falls" => "arena.market_falls.llms_txt",
      "/alpha-arena/last-years-best" => "arena.last_years_best.llms_txt",
      "/pricing" => "seo.pricing",
      "/articles" => "articles.index"
    }.freeze

    def call
      [
        "# #{SeoHelper::SITE_NAME}",
        "> #{translate('seo.llms_txt.summary')}",
        section(translate("seo.llms_txt.sections"), site_links),
        section(translate("seo.llms_txt.articles"), article_links(:en)),
        section(translate("seo.llms_txt.french_articles"), article_links(:fr))
      ].join("\n\n") << "\n"
    end

    private

    def site_links
      SECTIONS.map do |path, scope|
        link(translate("#{scope}.title"), "#{SITE_URL}#{path}", translate("#{scope}.description"))
      end
    end

    def article_links(locale)
      articles.map { |article| link(article.title(locale), article.url(locale), article.description(locale)) }
    end

    def articles
      @articles ||= Article::CATEGORIES.flat_map { |category| Article.in_category(category) }
    end

    def section(heading, links)
      "## #{heading}\n\n#{links.join("\n")}"
    end

    def link(title, url, description)
      "- [#{title.squish}](#{url}): #{description.squish}"
    end

    def translate(key)
      I18n.t(key, locale: LOCALE)
    end
  end
end
