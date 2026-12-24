# frozen_string_literal: true

# Bonds don't trade on these days, although New York's stock exchange is open.
module BondHolidays
  # Both holidays fell on other dates before.
  FIRST_YEAR = 1978

  def self.include?(day) = day.year >= FIRST_YEAR && (columbus_day?(day) || veterans_day?(day))

  # The second Monday of October.
  def self.columbus_day?(day) = day.month == 10 && day.monday? && day.day.between?(8, 14)

  # A Saturday's holiday isn't moved to the Friday before.
  def self.veterans_day?(day) = day.month == 11 && (day.day == 11 || (day.day == 12 && day.monday?))
end
