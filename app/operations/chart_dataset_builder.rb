# frozen_string_literal: true

class ChartDatasetBuilder
  def self.build(label:, data:, type: :main)
    colors = dataset_colors(type)
    {
      label: label,
      data: data,
      borderColor: colors[:border],
      backgroundColor: colors[:background],
      tension: 0.1,
      fill: false
    }
  end

  def self.dataset_colors(type)
    case type
    when :comparison
      {
        border: "rgb(255, 99, 132)",
        background: "rgba(255, 99, 132, 0.2)"
      }
    else # :main or default
      {
        border: "rgb(75, 192, 192)",
        background: "rgba(75, 192, 192, 0.2)"
      }
    end
  end
end
