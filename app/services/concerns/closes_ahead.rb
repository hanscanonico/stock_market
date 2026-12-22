# frozen_string_literal: true

# How far a series of @closes moved in the months after one of its @dates.
module ClosesAhead
  private

  # Nil until the prices reach the end of the window.
  def change_after(index, months)
    target = @dates[index] >> months
    return if target > @dates.last

    change(index, (@dates.bsearch_index { |date| date > target } || @dates.size) - 1)
  end

  def change(from, to) = ((@closes[to] / @closes[from]) - 1) * 100
end
