# frozen_string_literal: true

module ChartDatasetHelper
  def build_dataset(label:, data:, border_color:)
    background_color = convert_to_background_color(border_color)

    {
      label: label,
      data: data,
      borderColor: border_color,
      backgroundColor: background_color,
      tension: 0.1,
      fill: false
    }
  end

  private

  def convert_to_background_color(border_color)
    border_color.gsub("rgb", "rgba").gsub(")", ", 0.2)")
  end
end
