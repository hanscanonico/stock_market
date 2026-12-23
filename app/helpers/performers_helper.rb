# frozen_string_literal: true

module PerformersHelper
  def performer_month_address(month) = performer_month_path(month.year, month.strftime("%m"))

  def month_and_year(month) = l(month, format: "%B %Y")
end
