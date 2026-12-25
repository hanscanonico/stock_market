# frozen_string_literal: true

module YearlyRuns
  class IndexPage
    # The French stocks have no run as long as the US ones.
    LISTED_FROM = { us: 7, cac40: 5 }.freeze

    Group = Data.define(:key, :result, :rows) do
      def from = LISTED_FROM.fetch(key)
      def span = result.spans.find { |span| span.years == from }
      def longest = result.rows.first&.years.to_i
      # Nil from the last closes of a year to the first ones of the next, which Paris reaches hours before New York.
      def year_under_way = (result.date.year if rows.any?(&:so_far))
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

    # Nil if the page stays on the last closes.
    def now
      return @now if defined?(@now)

      rows = closes.flat_map(&:rows)
      @now = (GroupReturns::PricesNow.build(rows: rows, session_date: first_date) if closes.any?(&:year_under_way))
    end

    def common_close(group) = now ? now.common_close(group.rows, group.result.date) : group.result.date

    private

    def first_date = closes.map { |group| group.result.date }.min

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
