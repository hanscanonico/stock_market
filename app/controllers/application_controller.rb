# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include SimulationTracking
  include Pagy::Method

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  before_action :redirect_www
  around_action :switch_locale

  private

  def redirect_www
    return unless Rails.env.production? && request.host == "www.vantage-ledger.com"

    redirect_to request.url.sub("://www.", "://"), status: :moved_permanently, allow_other_host: true
  end

  def switch_locale(&)
    locale = if user_signed_in?
               session[:locale]&.to_sym || locale_from_browser
             else
               locale_from_browser
             end
    locale = I18n.default_locale unless I18n.available_locales.include?(locale)
    I18n.with_locale(locale, &)
  end

  def locale_from_browser
    header = request.env["HTTP_ACCEPT_LANGUAGE"].to_s
    header.scan(/[a-z]{2}/i).each do |lang|
      locale = lang.downcase.to_sym
      return locale if I18n.available_locales.include?(locale)
    end
    nil
  end
end
