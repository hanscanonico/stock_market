# frozen_string_literal: true

module HomePageHelper
  def home_plan_answer(plan)
    amounts = { amount: plan.amount, value: plan.worth, invested: plan.invested }
              .transform_values { home_plan_money(it, plan) }
    t("homepage.plan.answer_html", asset: plan.asset.name_in_text, start: month_and_year(plan.start), **amounts)
  end

  def home_plan_waiting(plan)
    t("homepage.plan.waiting_html", fall: waiting_plan_fall, value: home_plan_money(plan.worth_waiting, plan))
  end

  def home_plan_chart_words(plan)
    names = [t("homepage.plan.worth"), t("homepage.plan.paid")]
    { label: strip_tags(home_plan_answer(plan)), names: names, keys: [t("homepage.plan.months"), *names] }
  end

  private

  def home_plan_money(value, plan) = article_money(value, plan.asset.currency, precision: 0)
end
