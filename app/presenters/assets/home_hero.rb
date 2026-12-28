# frozen_string_literal: true

module Assets
  class HomeHero
    def self.build = new

    def idea = @idea ||= Arena::TestedIdea.build
    def claude = @claude ||= Arena::ClaudePage.build
    def alert_example = @alert_example ||= PriceAlerts::Example.build
  end
end
