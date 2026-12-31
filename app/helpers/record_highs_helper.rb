# frozen_string_literal: true

module RecordHighsHelper
  def record_alert(record, live)
    return unless live.price.to_f.round(2) < record.close.round(2)

    level_alert(live.asset, record.close, article_number(record.close))
  end

  def record_count_text(index)
    year = index.last_date.year
    t("record_highs.count", count: index.records_in(year), year: year, total: article_number(index.total, precision: 0),
                            from: index.counted_from.year, share: whole_percent(index.share))
  end

  def record_highs_chart_words(index)
    counts = index.chart.values
    year, most = index.most_records
    { title: t("record_highs.chart.title"),
      label: t("record_highs.chart.label", name: index.name, from: counts.keys.first, most: most, year: year),
      texts: counts.map { |shown, (count)| [shown.to_s, t("record_highs.chart.records", count: count)] },
      short_names: year_names(counts.keys) }
  end

  def record_answer_text(index)
    return unless index.five_years_known?

    year, five_years = index.horizons.values_at(12, 60)
    t("record_highs.answer", name: index.name,
                             year: whole_percent(year.after_record.rise_share),
                             any_year: whole_percent(year.after_any_day.rise_share),
                             five_years: whole_percent(five_years.after_record.rise_share),
                             any_five_years: whole_percent(five_years.after_any_day.rise_share))
  end

  def whole_percent(value) = article_percent(value, signed: false, precision: 0)
end
