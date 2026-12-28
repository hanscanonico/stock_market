# frozen_string_literal: true

module HomePageHelper
  def home_plan_answer(plan)
    amounts = { amount: plan.amount, value: plan.worth, invested: plan.invested }
              .transform_values { article_money(it, plan.asset.currency, precision: 0) }
    t("homepage.plan.answer_html", start: month_and_year(plan.start), **amounts)
  end

  def home_plan_chart_words(plan)
    names = [t("homepage.plan.worth"), t("homepage.plan.paid")]
    { label: strip_tags(home_plan_answer(plan)), names: names, keys: [t("homepage.plan.months"), *names] }
  end
end
