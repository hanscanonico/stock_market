# frozen_string_literal: true

# Not ApplicationController: allow_browser would answer 406 to a calendar app, and every reader gets the same copy.
class MarketDateFilesController < ActionController::API
  def show
    expires_in 1.hour, public: true
    locale = request.path_parameters[:locale]&.to_sym || I18n.default_locale
    send_data MarketDates::CalendarFileService.call(locale: locale),
              type: "text/calendar; charset=utf-8", filename: "market-dates.ics"
  end
end
