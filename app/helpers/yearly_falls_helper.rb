# frozen_string_literal: true

module YearlyFallsHelper
  def this_year_fall_text(index)
    year = index.this_year
    t("yearly_falls.#{year.fall.zero? ? 'no_fall' : 'this_year'}_html",
      year: index.last_date.year, date: l(index.last_date, format: :session), fall: article_gap(year.fall),
      from: fall_day(year.from, year, "day"), to: fall_day(year.to, year, "day"))
  end

  def this_year_change_text(so_far)
    t("yearly_falls.change_html", previous: so_far.date.year - 1, **so_far_texts(so_far))
  end

  def corrections_text(index)
    t("yearly_falls.corrections", size: YearlyFalls::IndexPage::CORRECTION, count: index.corrections.size,
                                  total: index.full_years.size, higher: index.corrections_ended_higher)
  end

  def usual_fall_text(index)
    t("yearly_falls.usual", median: article_percent(index.median_fall.abs, signed: false),
                            average: article_percent(index.average_fall.abs, signed: false))
  end

  def calmest_and_hardest_text(index)
    calm_year, calmest = index.calmest
    hard_year, hardest = index.hardest
    t("yearly_falls.calmest_and_hardest", calm_year: calm_year, calm: article_percent(calmest.fall),
                                          hard_year: hard_year, hard: article_percent(hardest.fall))
  end

  def yearly_falls_chart_words(index)
    years = index.chart.values
    { title: t("yearly_falls.chart.title"), label: t("yearly_falls.chart.label", name: index.name),
      series: [t("yearly_falls.chart.change"), t("yearly_falls.chart.fall")],
      rows: years.map do |year, (change, fall)|
        [yearly_fall_label(index, year), article_percent(change), article_gap(fall)]
      end,
      short_names: years.keys.map { |year| year if (year % 10).zero? } }
  end

  # The asterisk is explained under the table.
  def yearly_fall_label(index, year) = year == index.last_date.year ? "#{year}*" : year

  def fall_days(year)
    [year.from, year.to].map { |date| fall_day(date, year, "short_day") }.join(" – ") unless year.fall.zero?
  end

  private

  # A fall can start on the last close of the year before, which reads backwards without its year.
  def fall_day(date, year, format)
    format = "#{format}_and_year" if date.year < year.to.year
    l(date, format: t("yearly_falls.formats.#{format}"))
  end
end
