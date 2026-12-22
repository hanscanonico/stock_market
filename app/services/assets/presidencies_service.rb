# frozen_string_literal: true

module Assets
  class PresidenciesService
    include Callable
    include ArticleDataQueries

    Term = Data.define(:name, :from, :to, :change, :yearly, :fall, :same_day)
    # +unfinished+ is the term of the last close, whose end our prices don't reach, and +days+ how far they go into it.
    Result = Data.define(:last_date, :terms, :unfinished, :days)

    def initialize(symbol:, presidencies:)
      @symbol = symbol
      @presidencies = presidencies
    end

    def call
      asset = find_assets([@symbol]).first
      cached("presidencies", [asset], @symbol, @presidencies) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @closes = closes_since_last_hole(asset)
      terms = @presidencies.filter_map { |presidency| term(presidency) }
      return if terms.empty?

      Result.new(last_date: last_date, terms: terms, unfinished: (terms.last if unfinished), days: days)
    end

    def term(presidency)
      closes = closes_during(presidency)
      return if closes.size < 2

      Term.new(**presidency.to_h, change: change(closes), yearly: yearly(closes), fall: deepest_fall(closes),
                                  same_day: same_day(presidency, closes))
    end

    # With the last close before the first day, without which there is nothing to measure from.
    def closes_during(presidency)
      first, last = [presidency.from, presidency.to].map { |day| @closes.rindex { |date, _| date < day } }
      first ? @closes[first..last] : []
    end

    def change(closes) = change_percent(closes.first.last, closes.last.last)

    def yearly(closes)
      years = (closes.last.first - closes.first.first) / 365.25
      (((closes.last.last / closes.first.last)**(1 / years)) - 1) * 100 if years >= 1
    end

    def deepest_fall(closes)
      peak = 0
      closes.map { |_, close| change_percent(peak = [peak, close].max, close) }.min
    end

    # Where the index stood after as many days as in the unfinished term.
    def same_day(presidency, closes)
      return if days.nil? || presidency.from + days >= presidency.to

      change(closes.take_while { |date, _| date <= presidency.from + days })
    end

    def unfinished = @presidencies.find { |presidency| (presidency.from...presidency.to).cover?(last_date) }

    def days = ((last_date - unfinished.from).to_i if unfinished)

    def last_date = @closes.last.first
  end
end
