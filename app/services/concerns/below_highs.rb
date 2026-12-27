# frozen_string_literal: true

# How far under its highest close until then a price stood, on the lowest day of each month.
module BelowHighs
  private

  # +bars+ are [date, close], the oldest first.
  def below_high(bars)
    high = 0
    bars.map do |date, close|
      high = [high, close].max
      [date, change_percent(high, close)]
    end
  end

  def lowest_of_each_month(changes)
    changes.group_by { |date, _| date.beginning_of_month }.map { |_, month| month.min_by(&:last) }
  end
end
