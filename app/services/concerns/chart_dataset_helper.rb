# frozen_string_literal: true

module ChartDatasetHelper
  def build_dataset(label:, data:, border_color: nil, type: nil)
    colors = resolve_colors(border_color, type)

    {
      label: label,
      data: data,
      borderColor: colors[:border],
      backgroundColor: colors[:background],
      tension: 0.1,
      fill: false
    }
  end

  private

  def resolve_colors(border_color, type)
    if border_color
      { border: border_color, background: convert_to_background_color(border_color) }
    else
      Charts::OptionsBuilderService.dataset_colors(type || :main)
    end
  end

  def convert_to_background_color(border_color)
    border_color.sub("rgb(", "rgba(").sub(")", ", #{Charts::OptionsBuilderService::FILL_OPACITY})")
  end
end
