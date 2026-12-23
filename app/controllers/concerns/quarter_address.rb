# frozen_string_literal: true

module QuarterAddress
  private

  # "q3" is July 1. The routes let nothing else than q1 to q4 through.
  def quarter_from(year, quarter)
    Date.new(year.to_i, (quarter.delete_prefix("q").to_i * 3) - 2)
  end
end
