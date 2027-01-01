# frozen_string_literal: true

require "csv"

module WarsAndAttacks
  # The page's list as a CSV file, one line for each event, in English.
  class FileService
    include Callable

    EVENT_HEADERS = %w[event kind news_date news_after_new_york_close lists source clock_starts_at_close_of].freeze
    FALL_HEADERS = %w[lowest_close_within_a_year sessions_to_come_back].freeze

    def initialize(result:)
      @result = result
    end

    def call
      I18n.with_locale(:en) do
        CSV.generate do |csv|
          csv << [*EVENT_HEADERS, *@result.rows.map { "change_after_#{it.sessions}_sessions" }, *FALL_HEADERS]
          @result.cases.each { csv << line(it) }
        end
      end
    end

    private

    def line(found)
      event = found.event
      [I18n.t("wars_and_attacks.events.#{event.key}"), event.kind, event.news_on, event.after_close,
       event.lists.map(&:publisher).join("; "), event.source, found.date,
       *found.changes.map { it&.round(2) }, found.low&.round(2), found.back]
    end
  end
end
