# frozen_string_literal: true

module PurchaseDaysHelper
  def purchase_day_name(day) = t("purchase_days.days.#{day}", default: :"purchase_days.days.other", day: day)

  def purchase_days_headline(index)
    period = index.headline
    best, worst = period.values.values_at(period.best, period.worst)
    t("purchase_days.headline", years: period.years, paid: article_money(period.paid, index.currency),
                                best: article_money(best, index.currency), worst: article_money(worst, index.currency),
                                gap: article_percent(period.spread, signed: false))
  end

  # The last session goes by a short name here, to keep the table within a phone.
  def ranked_purchase_cell(period, rank, currency)
    day = period.public_send(rank)
    name = day == :last ? t("purchase_days.last") : t("purchase_days.on_date", day: purchase_day_name(day))
    purchase_value_cell(period.values[day], currency) { name }
  end

  def purchase_value_cell(value, currency, &)
    tag.td(safe_join([article_money(value, currency), tag.span(class: "period-table-note", &)], " "))
  end
end
