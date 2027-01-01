# frozen_string_literal: true

module BookTests
  DEFAULT_RATES = { before: 8, since: 5, held_before: 8, held_since: 10 }.freeze

  # A test of +book+ from +from+, at the end of each month: the strategy and the S&P 500 grow by their yearly
  # percentages before and since the month after its text, with one fall of 10% and 30% two weeks into that month.
  def store_book_test(book, from: book.splits_on << 96, through: Date.new(2026, 6, 30), **rates)
    rates = DEFAULT_RATES.merge(rates)
    days = month_ends(from, through)
    dip = (days.find { |day| day >= book.splits_on } + 14).then { |day| day.on_weekday? ? day : day.next_weekday }
    equity, benchmark = [%i[before since], %i[held_before held_since]].map do |before, since|
      dipped(book_curve(days, book.splits_on, rates[before], rates[since]), dip, before == :before ? 0.9 : 0.7)
    end
    create(:arena_backtest, :book, example_key: book.key[:example_key], starts_on: from, ends_on: through,
                                   data_through: through, equity: equity, benchmark: benchmark)
  end

  # Each book's test, with the same rates unless +rates+ gives others by book: { "ivy" => { since: 12 } }.
  def store_book_tests(rates = {}, **)
    Arena::Book.all.to_a.each { |book| store_book_test(book, **rates.fetch(book.id, {}), **) }
  end

  private

  def month_ends(from, through)
    ends = (from..through).select(&:on_weekday?).chunk_while { |day, following| day.month == following.month }.map(&:last)
    [from.on_weekday? ? from : from.next_weekday, *ends].uniq
  end

  def book_curve(days, splits_on, before, since)
    pivot = days.rfind { |day| day < splits_on } || days.first
    days.map do |day|
      years_before, years_since = [[day, pivot].min - days.first, [day - pivot, 0].max].map { |span| span / 365.25 }
      [day.iso8601, 100_000 * ((1 + (before / 100.0))**years_before) * ((1 + (since / 100.0))**years_since)]
    end
  end

  def dipped(curve, day, factor)
    before = curve.rindex { |date, _| date < day.iso8601 }
    [*curve[..before], [day.iso8601, curve[before].last * factor], *curve[(before + 1)..]]
  end
end

RSpec.configure do |config|
  config.include BookTests
end
