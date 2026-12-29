# frozen_string_literal: true

module Assets
  # What a visitor finds above the list: an answer from each tool, rather than its name.
  class HomePage
    MATCHES = 5

    def self.build = new

    def idea = @idea ||= Arena::TestedIdea.build
    def plan = @plan ||= Investments::ExamplePlan.build
    def alert_example = @alert_example ||= PriceAlerts::Example.build
    def claude = @claude ||= Arena::ClaudePage.build
    def pictures = @pictures ||= MarketStatistics::GROUPS.keys.filter_map { MarketStatistics::Pictures.of(it) }

    # Works out what the app keeps until the next prices.
    def prepare = [plan, screen, alert_example]

    # Nil on a day when no stock matches.
    def screen
      return @screen if defined?(@screen)

      found = Screeners::ReadyScreensService.call
      @screen = found.example.try do |example|
        Screeners::ReadyScreenPage.build(screen: example, result: found, limit: MATCHES, live: false)
      end
    end
  end
end
