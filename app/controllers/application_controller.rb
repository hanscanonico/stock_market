# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include SimulationTracking
  include Pagy::Backend

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  around_action :switch_locale

  private

  def switch_locale(&)
    locale = session[:locale] || I18n.default_locale
    I18n.with_locale(locale, &)
  end
end
