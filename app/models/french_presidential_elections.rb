# frozen_string_literal: true

module FrenchPresidentialElections
  Election = Data.define(:first_round, :second_round) do
    delegate :year, to: :first_round
  end

  # Every vote since our CAC 40 prices begin, in March 1990, and the next one.
  ALL = [
    [Date.new(1995, 4, 23), Date.new(1995, 5, 7)],
    [Date.new(2002, 4, 21), Date.new(2002, 5, 5)],
    [Date.new(2007, 4, 22), Date.new(2007, 5, 6)],
    [Date.new(2012, 4, 22), Date.new(2012, 5, 6)],
    [Date.new(2017, 4, 23), Date.new(2017, 5, 7)],
    [Date.new(2022, 4, 10), Date.new(2022, 4, 24)],
    [Date.new(2027, 4, 18), Date.new(2027, 5, 2)]
  ].map { |first_round, second_round| Election.new(first_round: first_round, second_round: second_round) }.freeze
end
