# frozen_string_literal: true

module CategoryColors
  BLUE   = "#3498db"
  ORANGE = "#f39c12"
  GREEN  = "#2ecc71"
  PURPLE = "#9b59b6"
  AMBER  = "#e67e22"
  TEAL   = "#1abc9c"
  RED    = "#e74c3c"
  SLATE  = "#34495e"
  GRAY   = "#95a5a6"

  CHART_COLORS = {
    "stock" => BLUE,
    "crypto" => ORANGE,
    "index" => GREEN,
    "foreign_exchange" => PURPLE,
    "commodity" => AMBER,
    "interest_rate" => TEAL,
    "bond" => RED,
    "etf" => SLATE
  }.freeze

  FALLBACK_COLOR = GRAY

  def self.for(category)
    CHART_COLORS.fetch(category, FALLBACK_COLOR)
  end
end
