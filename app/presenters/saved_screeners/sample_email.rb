# frozen_string_literal: true

module SavedScreeners
  # What the email of a ready-made screen would say of the last close, or nil if nothing matched.
  SampleEmail = Data.define(:screener, :matches) do
    def self.build
      result = Screeners::ReadyScreensService.call
      screen = Screeners::ReadyScreen::ALL.find { |ready| result.matches[ready.slug].present? }
      return unless screen

      name = I18n.t("subscriptions.new.emails.screens.#{screen.key}")
      new(screener: SavedScreener.new(name: name, **screen.criteria_params), matches: result.matches[screen.slug])
    end

    def total = matches.size
    def shown = matches.first(self.class::ROWS)
    def hidden_count = total - shown.size
  end

  SampleEmail::ROWS = 4
end
