# frozen_string_literal: true

module ChartDatasetHelper
  def build_dataset(label:, data:, border_color:)
    {
      label: label,
      data: data,
      **line_colors(border_color),
      tension: 0.1,
      fill: false
    }
  end

  private

  def line_colors(color)
    fill = color.sub("rgb(", "rgba(").sub(")", ", #{Charts::OptionsBuilderService::FILL_OPACITY})")
    { borderColor: color, backgroundColor: fill }
  end
end
