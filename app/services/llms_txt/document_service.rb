# frozen_string_literal: true

module LlmsTxt
  # Follows https://llmstxt.org: an H1, a blockquote summary, then H2 sections of markdown links.
  class DocumentService
    include Callable

    LOCALE = :en
    SITE_URL = SeoHelper::SITE_URL
    SECTIONS = {
      "/instruments" => "seo.instruments",
      "/market-statistics" => "market_statistics.llms_txt",
      **MarketStatistics::PAGES.transform_values { |scope| "#{scope}.llms_txt" },
      "/movers" => "seo.movers",
      "/compare" => "seo.compare",
      "/stock-alerts" => "stock_alerts.llms_txt",
      "/screeners" => "seo.screener",
      "/screeners/oversold-stocks" => "seo.oversold",
      "/screeners/overbought-stocks" => "seo.overbought",
      "/screeners/stocks-crossing-above-200-day-moving-average" => "seo.above_average",
      "/screeners/stocks-crossing-below-200-day-moving-average" => "seo.below_average",
      "/investment_simulations" => "seo.investment_simulation",
      "/alpha-arena" => "seo.alpha_arena",
      "/alpha-arena/claude" => "arena.claude.seo",
      "/alpha-arena/stock-picks" => "arena.stock_picks.seo",
      "/alpha-arena/results" => "arena.results.seo",
      "/alpha-arena/examples" => "arena.examples.seo",
      "/alpha-arena/portfolios" => "arena.portfolios.llms_txt",
      "/alpha-arena/rotations" => "arena.rotations.llms_txt",
      "/alpha-arena/buy-and-hold" => "arena.buy_and_hold.llms_txt",
      "/alpha-arena/best-strategy" => "arena.best_strategy.llms_txt",
      "/alpha-arena/skill-or-luck" => "arena.skill_or_luck.llms_txt",
      "/alpha-arena/win-rate" => "arena.win_rate.llms_txt",
      "/alpha-arena/signals" => "arena.signals.llms_txt",
      "/alpha-arena/trading-costs" => "arena.trading_costs.llms_txt",
      "/alpha-arena/take-profit" => "arena.take_profit.llms_txt",
      "/alpha-arena/market-falls" => "arena.market_falls.llms_txt",
      "/alpha-arena/last-years-best" => "arena.last_years_best.llms_txt",
      "/alpha-arena/since-the-book" => "arena.since_the_book.llms_txt",
      "/alpha-arena/stop-loss" => "arena.stop_loss.llms_txt",
      "/alpha-arena/indicator-settings" => "arena.indicator_settings.llms_txt",
      "/ai-assistants" => "ai_assistants.seo",
      "/letter-to-yourself" => "letters.seo",
      "/stock-picking-contest" => "contests.seo",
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
      I18n.t(key, locale: LOCALE, price: ProPrice::CURRENT)
    end
  end
end
