# frozen_string_literal: true

class ChartDatasetBuilder
  def self.build(label:, data:, type: :main)
    colors = ChartOptionsBuilder.dataset_colors(type)
    {
      label: label,
      data: data,
      borderColor: colors[:border],
      backgroundColor: colors[:background],
      tension: 0.1,
      fill: false
    }
  end
end
