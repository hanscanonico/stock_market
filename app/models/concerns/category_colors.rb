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
    Assets::Base::Category::STOCK => BLUE,
    Assets::Base::Category::CRYPTO => ORANGE,
    Assets::Base::Category::INDEX => GREEN,
    Assets::Base::Category::FOREIGN_EXCHANGE => PURPLE,
    Assets::Base::Category::COMMODITY => AMBER,
    Assets::Base::Category::INTEREST_RATE => TEAL,
    Assets::Base::Category::BOND => RED,
    Assets::Base::Category::ETF => SLATE
  }.freeze

  FALLBACK_COLOR = GRAY

  def self.for(category)
    CHART_COLORS.fetch(category, FALLBACK_COLOR)
  end
end
