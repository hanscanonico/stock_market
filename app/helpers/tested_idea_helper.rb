# frozen_string_literal: true

module TestedIdeaHelper
  # A guide about a single strategy has no buttons to name it.
  def tested_idea_title(idea)
    idea.templates.many? ? t("homepage.tested_idea.title") : t("homepage.tested_idea.title_of", name: idea.name)
  end

  def tested_idea_names(idea) = idea.ideas.index_with { |example| example.template.name }

  # The four of the page, then the one that the visitor looked up.
  def tested_asset_names(idea)
    names = idea.assets.index_with { |example| tested_asset_name(example.symbol) }
    idea.looked_up ? names.merge(idea.looked_up => idea.asset.common_name) : names
  end

  def tested_asset_name(symbol) = symbol == "SPY" ? t("homepage.tested_idea.sp500") : arena_asset_label(symbol)

  # [[name, final amount, notes]]
  def tested_idea_figures(idea)
    test = idea.test
    share = test.trade_record&.days_invested_pct
    invested = t("homepage.tested_idea.invested", share: arena_share(share)) if share
    [[idea.name, test.final_value, [tested_idea_drop(test.max_drawdown_pct), invested].compact],
     [t("homepage.tested_idea.holding"), test.benchmark_value,
      [tested_idea_drop(test.benchmark_max_drawdown_pct), t("homepage.tested_idea.always_invested")]]]
  end

  # Of a card, or of the page of a test on a single asset.
  def tested_on_stocks(tested)
    counted = tested.on_stocks or return
    stocks = link_to(arena_counted("homepage.tested_idea.us_stocks", counted.total),
                     arena_example_path(tested.template.slug, anchor: "on_stocks"), data: { turbo_frame: "_top" })
    t("homepage.tested_idea.on_stocks_html", share: arena_share(counted.beat_pct), stocks: stocks)
  end

  # What a trader asks next: the numbers behind the rule, and how often it traded.
  def tested_idea_details(idea)
    record = idea.test.trade_record
    trades = record && arena_counted("homepage.tested_idea.trades", record.closed_trades_count,
                                     won: arena_count(record.winning_trades_count))
    [*arena_template_rules(idea.template), trades].compact
  end

  def tested_idea_stance(idea)
    since = idea.stance.since
    t(arena_stance_key(idea.stance), scope: "homepage.tested_idea.stances", asset: idea.asset_in_text,
                                     on: arena_date(idea.test.data_through), since: since && arena_date(since))
  end

  def tested_idea_drop(pct) = t("homepage.tested_idea.drop", drop: arena_share(pct.abs))

  # The figures above the chart are its legend.
  def tested_idea_chart_words(idea)
    test = idea.test
    { label: arena_example_line(test), names: [idea.name, t("homepage.tested_idea.holding")],
      keys: [t("homepage.tested_idea.chart", dates: arena_dates(test.starts_on, test.ends_on))] }
  end
end
