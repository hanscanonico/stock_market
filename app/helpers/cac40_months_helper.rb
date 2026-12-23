# frozen_string_literal: true

module Cac40MonthsHelper
  def cac40_month_address(month) = cac40_month_path(month.year, month.strftime("%m"))
end
