# frozen_string_literal: true

module ChartDatasetHelper
  # On a phone, the circles of more days than these touch.
  MOST_CIRCLES = 40

  def build_dataset(label:, data:, border_color:)
    {
      label: label,
      data: data,
      **line_colors(border_color),
      tension: 0.1,
      fill: false,
      pointRadius: data.size > MOST_CIRCLES ? 0 : 3,
      pointHoverRadius: 4
    }
  end

  private

  def line_colors(color)
    fill = color.sub("rgb(", "rgba(").sub(")", ", #{Charts::OptionsBuilderService::FILL_OPACITY})")
    { borderColor: color, backgroundColor: fill }
  end
end
