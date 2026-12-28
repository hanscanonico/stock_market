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
    amounts = plans.map { article_money(it.amount, it.series.currency) }.uniq
    plan = t("investment_simulations.outcome.monthly",
             amount: amounts.to_sentence(two_words_connector: t("investment_simulations.outcome.either")))
    t("articles.data.plan.title", plan: plan, month: month_and_year(plans.first.rows.first.start_date))
  end

  def article_plan_note(plans)
    left_out = Asset.in_symbol_order(plans.map { it.series.symbol }).select(&:leaves_out_dividends?).map(&:common_name)
    safe_join([t("articles.data.plan.note_html", date: article_date(plans.first.as_of)),
               (t("articles.data.plan.without_dividends", names: left_out.to_sentence) if left_out.any?)].compact, " ")
  end

  private

  def article_plan_fields(symbol, amount, start_date, compare_with)
    { amount: amount, start_date: start_date,
      assets: { asset_symbol: symbol, comparison_asset_symbol: compare_with }.compact }
  end
end
