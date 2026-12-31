# frozen_string_literal: true

module NotableEvents
  # The page that a finished month opens: the year's for December, the quarter's for a quarter's last month.
  module Period
    def self.variant(month)
      return "year" if month.month == 12

      (month.month % 3).zero? ? "quarter" : "month"
    end

    # What Markets::PeriodPage.at takes after the year.
    def self.part(month)
      case variant(month)
      when "quarter" then "q#{month.month / 3}"
      when "month" then format("%02d", month.month)
      end
    end
  end
end
