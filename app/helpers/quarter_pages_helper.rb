# frozen_string_literal: true

module QuarterPagesHelper
  def quarter_in_words(quarter) = t("quarter_pages.names.#{quarter_param(quarter)}", year: quarter.year)
  def quarter_and_year(quarter) = t("quarters.name", number: quarter.quarter, year: quarter.year)
  def market_quarter_address(quarter) = market_quarter_path(quarter.year, quarter_param(quarter))
  def performer_quarter_address(quarter) = performer_quarter_path(quarter.year, quarter_param(quarter))
  def cac40_quarter_address(quarter) = cac40_quarter_path(quarter.year, quarter_param(quarter))
  def largest_etf_quarter_address(quarter) = largest_etf_quarter_path(quarter.year, quarter_param(quarter))

  private

  def quarter_param(quarter) = "q#{quarter.quarter}"
end
