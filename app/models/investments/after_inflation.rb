# frozen_string_literal: true

module Investments
  # What a simulation put in, in the money of the month it is valued in, against what it ended with. Valued after the
  # last month published, it counts the months since as no inflation, and says so in +unpublished+.
  AfterInflation = Data.define(:month, :invested, :value, :read_on, :unpublished, :skipped) do
    # Nil when a purchase comes before the first month of the index.
    def self.of(index:, amount:, purchases:, valued_on:, value:)
      months = [*purchases, valued_on].map(&:beginning_of_month)
      return if months.min < index.first_month

      valued = valued_on.beginning_of_month
      base = [valued, index.last_month].min
      invested = purchases.sum do |date|
        month = date.beginning_of_month
        month >= base ? amount : amount * index.level(base) / index.level(month)
      end
      new(month: base, invested: invested, value: value, read_on: index.read_on,
          unpublished: valued > base, skipped: index.skipped_months & months)
    end

    def gain_percent = ((value / invested) - 1) * 100
  end
end
