# frozen_string_literal: true

module MarketDates
  class IndexPage
    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def events = @events ||= MarketCalendar.since(Date.current)
    def years = events.group_by { |event| event.date.year }
    def next_event = events.find { |event| event.starts_at.nil? || event.starts_at.future? }
    def incomplete_years = years.keys.reject { |year| MarketCalendar.decisions_known?(year) }

    # The year people add to their search.
    def year = events.first&.date&.year || Date.current.year

    # A reader finds the hour of their own market first.
    def cities = @locale == :fr ? %i[paris new_york] : %i[new_york paris]
  end
end
