# frozen_string_literal: true

module ArticlePlansHelper
  # What a monthly plan is worth at the last close, and a form that asks the simulation for the reader's own.
  def article_plan(symbol, amount:, start_date:, compare_with: nil)
    symbols = [symbol, compare_with].compact
    plans = Articles::MonthlyPlansService.call(symbols: symbols, amount: amount, start_date: start_date)
    article_data_block("plan", plans.presence, asked: article_plan_fields(symbol, amount, start_date, compare_with))
  end

  # "What $200 a month since March 2000 is worth", with both amounts for two currencies.
  def article_plan_title(plans)
    either = t("investment_simulations.outcome.either")
    plan = t("investment_simulations.outcome.monthly",
             amount: article_plan_amounts(plans).to_sentence(two_words_connector: either))
    t("articles.data.plan.title", plan: plan, month: month_and_year(plans.first.rows.first.start_date))
  end

  # What the plan was worth at the end of each year, and is now, beside the money invested by then.
  def article_plan_chart_words(plan)
    title = t("articles.data.plan.chart", name: plan.series.name)
    keys = [t("articles.data.plan.worth"), t("investment_simulations.chart.invested_end")]
    years = plan.rows.first.years
    rows = years.map { |year, amounts| [year, *amounts.map { article_money(it, plan.series.currency) }] }
    { title: title, label: title, keys: keys, texts: column_texts(series: keys, rows: rows),
      short_names: year_names(years.keys), currency: plan.series.currency }
  end

  def article_plan_note(plans)
    left_out = Asset.in_symbol_order(plans.map { it.series.symbol }).select(&:leaves_out_dividends?).map(&:common_name)
    safe_join([t("articles.data.plan.note_html", close: article_plan_close(plans)),
               (t("articles.data.plan.two_currencies") if article_plan_amounts(plans).many?),
               (t("articles.data.plan.without_dividends", names: left_out.to_sentence) if left_out.any?)].compact, " ")
  end

  private

  def article_plan_amounts(plans) = plans.map { article_money(it.amount, it.series.currency) }.uniq

  # One date, or that of each asset while one market has closed and the other not yet.
  def article_plan_close(plans)
    return article_date(plans.first.as_of) if plans.map(&:as_of).uniq.one?

    closes = plans.map { t("articles.data.plan.close_html", date: article_date(it.as_of), name: it.series.name) }
    to_sentence(closes, two_words_connector: t("articles.data.plan.and_close"))
  end

  def article_plan_fields(symbol, amount, start_date, compare_with)
    { amount: amount, start_date: start_date,
      assets: { asset_symbol: symbol, comparison_asset_symbol: compare_with }.compact }
  end
end
