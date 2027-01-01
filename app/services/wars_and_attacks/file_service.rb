# frozen_string_literal: true

require "csv"

module WarsAndAttacks
  # The page's list as a CSV file, in English: the events counted with their figures, then those left out.
  class FileService
    include Callable

    EVENT_HEADERS = %w[event kind event_date news_date news_after_new_york_close lists counted source].freeze
    FALL_HEADERS = %w[lowest_close_within_a_year sessions_to_come_back].freeze

    def initialize(result:)
      @result = result
    end

    def call
      I18n.with_locale(:en) do
        CSV.generate do |csv|
          figure_headers = ["clock_starts_at_close_of", *@result.rows.map { "change_after_#{it.sessions}_sessions" },
                            *FALL_HEADERS]
          csv << [*EVENT_HEADERS, *figure_headers]
          @result.cases.each { csv << [*event_line(it.event), *figures(it)] }
          WarList.left_out.each { csv << [*event_line(it), *Array.new(figure_headers.size)] }
        end
      end
    end

    private

    def event_line(event)
      [I18n.t("wars_and_attacks.events.#{event.key}"), event.kind, event.on, event.news_on, event.after_close,
       event.lists.map(&:publisher).join("; "), event.counted?, event.source]
    end

    def figures(found) = [found.date, *found.changes.map { it&.round(2) }, found.low&.round(2), found.back]
  end
end
