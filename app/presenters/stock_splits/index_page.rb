# frozen_string_literal: true

module StockSplits
  class IndexPage
    def self.build
      new
    end

    delegate :session_date, :events, to: :result

    def last_year = (session_date || Date.current).year
    def first_year = last_year - Assets::StockSplitsService::YEARS + 1

    # { year => [event] }, newest first, with the years that had no split.
    def events_by_year
      by_year = events.group_by { |event| event.date.year }
      last_year.downto(first_year).index_with { |year| by_year.fetch(year, []) }
    end

    def ratio(split) = I18n.t("stock_splits.ratio", new: split.new_shares, old: split.old_shares)
    def reverse_note(split) = (I18n.t("stock_splits.reverse") if split.reverse?)

    private

    def result
      @result ||= Assets::StockSplitsService.call
    end
  end
end
