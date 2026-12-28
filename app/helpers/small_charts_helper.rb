# frozen_string_literal: true

module SmallChartsHelper
  # The lines across a chart, each with the text of its value.
  def chart_levels(chart) = chart.levels.map { |level| [level, yield(level.value)] }

  # The texts of the last point, each with the longest that takes its place while the chart is read.
  def chart_legend(readings)
    readings.map(&:last).transpose.map { |texts| [texts.last, texts.max_by(&:length)] }
  end

  # The scale is explained further down the page.
  def growth_chart_title(amount)
    t("growth_chart.title_html", amount: amount,
                                 scale: link_to(t("growth_chart.log_scale"), "#log_scale", data: { turbo: false }))
  end

  # Of each point: % across the chart, and one text for its date and for each line. The first point is a day, and the
  # others the end of a month.
  def growth_readings(chart, names:, currency:)
    chart.readings.each_with_index.map do |point, index|
      amounts = names.zip(point.amounts).map { |name, amount| "#{name} #{article_money(amount, currency)}" }
      [point.across, 0, [l(point.date, format: index.zero? ? :session : "%b %Y"), *amounts]]
    end
  end

  # For a chart whose legend stays: the texts of a point take its place together.
  def readings_in_one(readings) = readings.map { |*place, texts| [*place, texts.join(" · ")] }
end
