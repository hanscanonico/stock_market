# frozen_string_literal: true

module ChartDatasetHelper
  # On a phone, the circles of a longer period touch.
  MOST_CIRCLES = 40

  def build_dataset(label:, data:, border_color:)
    {
      label: label,
      data: data,
      **line_colors(border_color),
      tension: 0.1,
      fill: false,
      **circles(data.compact.size)
    }
  end

  private

  def circles(days) = days > MOST_CIRCLES ? { pointRadius: 0 } : {}

  def line_colors(color)
    fill = color.sub("rgb(", "rgba(").sub(")", ", #{Charts::OptionsBuilderService::FILL_OPACITY})")
    { borderColor: color, backgroundColor: fill }
  end
end
