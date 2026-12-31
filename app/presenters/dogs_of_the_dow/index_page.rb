# frozen_string_literal: true

module DogsOfTheDow
  class IndexPage
    Record = Data.define(:years) do
      def total = years.size
      def ahead = years.count(&:ahead?)
      def first_year = years.first.year
      def last_year = years.last.year
      def yearly = compounded(&:average)
      def fund_yearly = compounded(&:fund)
      def answer = { 0 => :none, total => :all }.fetch(ahead, :some)

      private

      def compounded(&)
        ((years.map(&).reduce(1) { |grown, change| grown * (1 + (change / 100)) }**(1.0 / total)) - 1) * 100
      end
    end

    def self.build = new

    # The year of the current ten, if +symbol+ is one of them.
    def self.year_of(symbol)
      return unless DogsOfTheDowLists.candidates.include?(symbol)

      build.current&.then { |year| year.year if year.dogs.any? { it.symbol == symbol } }
    end

    def last_date = (session.date if years.any?)

    # Oldest first.
    def years = @years ||= YearsService.call(session: session)

    def under_way = years.find { it.begun? && !it.finished }
    # The next ten, set or ranked, before their first session.
    def coming = years.find { !it.begun? }
    def record = (Record.new(years: full_years) if full_years.any?)
    def table = years.select(&:begun?).reverse

    # A finished year that lacks a close keeps its place, so that the years stay evenly spaced.
    def chart
      Charts::Columns.new(years.select(&:finished).to_h { [it.year, [it.average, it.fund]] }) if full_years.any?
    end

    def ranked = years.rfind(&:ranked_on)

    # Those of the year under way, or the next ten once their list is set.
    def current = years.reject { it.provisional || it.finished }.last
    def checked_on(year) = DogsOfTheDowLists::LISTS[year.year]&.checked_on

    def name_of(symbol) = names.fetch(symbol, symbol)
    def listed?(symbol) = assets.key?(symbol)

    private

    def full_years = @full_years ||= years.select { it.finished && it.compared? }

    def names
      @names ||= assets.transform_values(&:processed_name).merge(DogsOfTheDowLists::UNLISTED.transform_values(&:name))
    end

    def assets = @assets ||= Asset.where(symbol: years.flat_map { it.dogs.map(&:symbol) }).index_by(&:symbol)

    def session
      @session ||= Assets::GroupSession.new(DogsOfTheDowLists::LISTS.values.last.thirty + [YearsService::FUND])
    end
  end
end
