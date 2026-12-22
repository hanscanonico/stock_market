# frozen_string_literal: true

module RecordHighsHelper
  def record_gap_text(index)
    return t("record_highs.at_record") if index.at_record?

    t("record_highs.below", close: article_number(index.last_close), date: l(index.last_date, format: :session),
                            gap: article_percent(-index.below_record, signed: false))
  end

  def record_count_text(index)
    year = index.last_date.year
    t("record_highs.count", count: index.records_in(year), year: year, total: article_number(index.total, precision: 0),
                            from: index.counted_from.year, share: whole_percent(index.share))
  end

  def record_answer_text(index)
    year, five_years = index.horizons.values_at(12, 60)
    t("record_highs.answer", name: index.name,
                             year: whole_percent(year.after_record.rise_share),
                             any_year: whole_percent(year.after_any_day.rise_share),
                             five_years: whole_percent(five_years.after_record.rise_share),
                             any_five_years: whole_percent(five_years.after_any_day.rise_share))
  end

  def whole_percent(value) = article_percent(value, signed: false, precision: 0)
end
