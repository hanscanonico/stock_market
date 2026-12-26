# frozen_string_literal: true

module ScreenerTracking
  extend ActiveSupport::Concern

  included do
    helper_method :screener_scans_remaining
  end

  def screener_scans_remaining
    screener_allowance.remaining if current_user
  end

  private

  def screener_allowance = @screener_allowance ||= Screeners::Allowance.new(current_user)
end
