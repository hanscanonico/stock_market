# frozen_string_literal: true

module ChartDatasetHelper
  # The closes of a few days show one by one.
  FEW_DAYS = 10

  def build_dataset(label:, data:, border_color:)
    { label: label, data: data, **line_colors(border_color), **circles(data.compact.size) }
  end

  private

  def circles(days) = days > FEW_DAYS ? {} : { pointRadius: 3 }

  def line_colors(color) = { borderColor: color, backgroundColor: tint(color) }

  def tint(color) = color.sub("rgb(", "rgba(").sub(")", ", #{Charts::OptionsBuilderService::FILL_OPACITY})")
end
