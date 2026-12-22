# frozen_string_literal: true

module Presidencies
  # A presidency counts every session from its first day to the eve of the next one's.
  Presidency = Data.define(:name, :from, :to)

  def self.list(starts, term_ends_on)
    [*starts, [nil, term_ends_on]].each_cons(2).map do |(name, from), (_, to)|
      Presidency.new(name: name, from: from, to: to)
    end
  end
  private_class_method :list

  # Truman and Johnson were sworn in after the close: their first day is the next one.
  UNITED_STATES = list(
    [
      ["Herbert Hoover", Date.new(1929, 3, 4)],
      ["Franklin D. Roosevelt", Date.new(1933, 3, 4)],
      ["Harry S. Truman", Date.new(1945, 4, 13)],
      ["Dwight D. Eisenhower", Date.new(1953, 1, 20)],
      ["John F. Kennedy", Date.new(1961, 1, 20)],
      ["Lyndon B. Johnson", Date.new(1963, 11, 23)],
      ["Richard Nixon", Date.new(1969, 1, 20)],
      ["Gerald Ford", Date.new(1974, 8, 9)],
      ["Jimmy Carter", Date.new(1977, 1, 20)],
      ["Ronald Reagan", Date.new(1981, 1, 20)],
      ["George H. W. Bush", Date.new(1989, 1, 20)],
      ["Bill Clinton", Date.new(1993, 1, 20)],
      ["George W. Bush", Date.new(2001, 1, 20)],
      ["Barack Obama", Date.new(2009, 1, 20)],
      ["Donald Trump", Date.new(2017, 1, 20)],
      ["Joe Biden", Date.new(2021, 1, 20)],
      ["Donald Trump", Date.new(2025, 1, 20)]
    ], Date.new(2029, 1, 20)
  )

  # Since our CAC 40 prices begin, in March 1990, with a first full presidency from 1995.
  FRANCE = list(
    [
      ["Jacques Chirac", Date.new(1995, 5, 17)],
      ["Nicolas Sarkozy", Date.new(2007, 5, 16)],
      ["François Hollande", Date.new(2012, 5, 15)],
      ["Emmanuel Macron", Date.new(2017, 5, 14)]
    ], Date.new(2027, 5, 14)
  )
end
