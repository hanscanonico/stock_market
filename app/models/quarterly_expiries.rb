# frozen_string_literal: true

# The days when futures and options on stocks and on indexes expire together, on the third Friday of each quarter's
# last month. If the exchange is closed that Friday, they expire on Thursday.
module QuarterlyExpiries
  MONTHS = [3, 6, 9, 12].freeze
  # The next Good Friday to fall on a third Friday is in 2160.
  GOOD_FRIDAYS = [Date.new(2008, 3, 21)].freeze
  # New York closes on June 19, or on the Friday before if that is a Saturday. Paris stays open.
  JUNETEENTH_SINCE = 2022

  def self.dates(years, juneteenth:)
    years.to_a.product(MONTHS).map do |year, month|
      friday = third_friday(year, month)
      closed = GOOD_FRIDAYS.include?(friday) || (juneteenth && juneteenth?(friday))
      closed ? friday - 1 : friday
    end
  end

  def self.third_friday(year, month)
    first = Date.new(year, month, 1)
    first + ((5 - first.wday) % 7) + 14
  end

  def self.juneteenth?(friday) = friday.year >= JUNETEENTH_SINCE && friday.month == 6 && friday.day.in?([18, 19])
  private_class_method :juneteenth?
end
