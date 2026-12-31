# frozen_string_literal: true

module YearlyRuns
  class IndexPage
    include LiveQuotes::ListedRows

    # The French stocks have no run as long as the US ones.
    LISTED_FROM = { us: 7, cac40: 5 }.freeze

    Group = Data.define(:key, :result, :rows) do
      def from = LISTED_FROM.fetch(key)
      def span = result.spans.find { |span| span.years == from }
      def longest = result.rows.first&.years.to_i
      # Nil from the last closes of a year to the first ones of the next, which Paris reaches hours before New York.
      def year_under_way = (result.last_year + 1 if rows.any?(&:so_far))
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the stocks of their own market first.
    def groups
      @groups ||= closes.map { |group| now ? group.with(rows: group.rows.map { |row| carried(row) }) : group }
    end

    def us = groups.find { |group| group.key == :us }
    # Nil without prices.
    def last_date = closes.map { |group| group.result.date }.max
    def members_checked_on = Cac40::CHECKED_ON

    # Nil if the page stays on the last closes. A group still on those of December follows no price, and holds no
    # other group back.
    def now
      return @now if defined?(@now)

      followed = closes.select(&:year_under_way)
      @now = GroupReturns::PricesNow.build(rows: followed.flat_map(&:rows),
                                           session_date: followed.map { |group| group.result.date }.min)
    end

    private

    def closes
      @closes ||= sessions.filter_map do |key, session|
        result = Assets::YearlyRunsService.call(session: session)
        next unless result

        Group.new(key: key, result: result, rows: result.rows.select { |row| row.years >= LISTED_FROM.fetch(key) })
      end
    end

    def sessions
      sessions = { us: Assets::UsSession.new, cac40: Assets::GroupSession.new(Cac40::SYMBOLS) }
      @locale == :fr ? sessions.to_a.reverse : sessions.to_a
    end

    def carried(row)
      row.so_far ? row.with(price: now.price_now(row), so_far: now.return_now(row, row.so_far)) : row
    end
  end
end
