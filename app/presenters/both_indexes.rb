# frozen_string_literal: true

# For a page that defines +sp500+ and +cac40+, each with its result, nil without enough prices.
module BothIndexes
  def indexes = @indexes ||= in_reading_order.select(&:result).to_a

  # Works out the second index only if the first has no result.
  def first_index = in_reading_order.find(&:result)

  private

  # A reader finds the index of their own market first.
  def in_reading_order = (@locale == :fr ? %i[cac40 sp500] : %i[sp500 cac40]).lazy.map { |index| send(index) }
end
