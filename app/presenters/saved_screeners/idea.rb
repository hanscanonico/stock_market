# frozen_string_literal: true

module SavedScreeners
  # +matches+ is nil before the first prices.
  Idea = Data.define(:screen, :matches) do
    def self.all
      found = Screeners::ReadyScreensService.call
      Screeners::ReadyScreen::ALL.map do |screen|
        new(screen: screen, matches: (found.matches.fetch(screen.slug, []) if found.session_date))
      end
    end

    def name = I18n.t("saved_screeners.ideas.#{screen.key}")
    def attributes = { name: name, category: "stock", **screen.criteria_params }

    def total = matches.size
    def shown = matches.first(self.class::SYMBOLS_SHOWN)
    def hidden_count = total - shown.size
  end

  Idea::SYMBOLS_SHOWN = 12
end
