# frozen_string_literal: true

module Investments
  # What a simulation put in and ended with, in the money of +month+, the last one whose consumer prices are out.
  # Amounts of months after it are taken as they are, and say so in +unpublished+.
  AfterInflation = Data.define(:month, :invested, :value, :read_on, :unpublished, :skipped) do
    # Nil when a purchase comes before the first month of the index.
    def self.of(index:, amount:, purchases:, valued_on:, value:)
      months = [*purchases, valued_on].map(&:beginning_of_month)
      return if months.min < index.first_month

      last = index.last_month
      worth = ->(money, month) { month > last ? money : money * index.level(last) / index.level(month) }
      new(month: last, invested: purchases.sum { worth.call(amount, it.beginning_of_month) },
          value: worth.call(value, valued_on.beginning_of_month), read_on: index.read_on,
          unpublished: months.max > last, skipped: index.skipped_months & months)
    end

    def gain_percent = ((value / invested) - 1) * 100
  end
end
