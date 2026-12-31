# frozen_string_literal: true

# How far the 50-day average of closes stands from the 200-day one, and the closes that move it to the other side.
module AverageGaps
  FAST = 50
  SLOW = 200

  # In percent, one for each close from the 200th.
  def self.of(closes)
    slow = averages(closes, SLOW)
    slow.zip(averages(closes, FAST).last(slow.size)).map { |below, fast| (((fast / below) - 1) * 100).round(9) }
  end

  def self.averages(closes, length) = closes.each_cons(length).map { |window| window.sum / length }

  # [session, golden] for each close that puts the fast average on the other side.
  def self.crosses(gaps)
    gaps.each_cons(2).with_index(SLOW).filter_map do |(before, after), session|
      [session, after.positive?] if before.positive? != after.positive?
    end
  end
end
