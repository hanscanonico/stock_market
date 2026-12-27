# frozen_string_literal: true

# What a small chart says, read without its JavaScript.
module SmallCharts
  def small_chart(position = 0)
    chart = all(".small-chart")[position]
    { label: chart.find("svg")["aria-label"], legend: chart.all(".small-chart-legend > span").map(&:text),
      scale: chart.all(".small-chart-scale span").map(&:text), names: chart.all(".small-chart-names span").map(&:text),
      readings: JSON.parse(chart["data-chart-reading-points-value"]).map(&:last) }
  end
end

RSpec.configure do |config|
  config.include SmallCharts, type: :system
end
