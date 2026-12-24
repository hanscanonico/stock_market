# frozen_string_literal: true

module ChartDatasetHelper
  def build_dataset(label:, data:, border_color:)
    {
      label: label,
      data: data,
      borderColor: border_color,
      backgroundColor: fill_color(border_color),
      tension: 0.1,
      fill: false
    }
  end

  private

  def fill_color(border_color)
    border_color.sub("rgb(", "rgba(").sub(")", ", #{Charts::OptionsBuilderService::FILL_OPACITY})")
  end
end
