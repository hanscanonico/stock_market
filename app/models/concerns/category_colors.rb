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
    Asset::Category::STOCK => BLUE,
    Asset::Category::CRYPTO => ORANGE,
    Asset::Category::INDEX => GREEN,
    Asset::Category::FOREIGN_EXCHANGE => PURPLE,
    Asset::Category::COMMODITY => AMBER,
    Asset::Category::INTEREST_RATE => TEAL,
    Asset::Category::BOND => RED,
    Asset::Category::ETF => SLATE
  }.freeze

  FALLBACK_COLOR = GRAY

  def self.for(category)
    CHART_COLORS.fetch(category, FALLBACK_COLOR)
  end
end
