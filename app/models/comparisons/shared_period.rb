# frozen_string_literal: true

module Comparisons
  # The closes of two assets on the first and the last day they share.
  class SharedPeriod < Data.define(:first, :last)
    Day = Data.define(:date, :closes) do
      # Between two rates, in points.
      def gap = PriceChange.new(first_price: closes.last, last_price: closes.first).points
    end

    def self.between(*values)
      closes = values.map { |list| list.index_by(&:date) }
      ends = closes.map(&:keys).reduce(:&).minmax.uniq
      new(*ends.map { |date| Day.new(date, closes.map { it[date].close }) }) if ends.many?
    end

    def changes
      first.closes.zip(last.closes).map do |start, finish|
        PriceChange.new(first_price: start, last_price: finish).percent_change
      end
    end
  end
end
