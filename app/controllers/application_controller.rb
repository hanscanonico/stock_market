# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include SimulationTracking
  include Pagy::Method
  include AnalyticsConsent
  include SignupAttribution

  allow_browser versions: :modern

  before_action :redirect_www
  before_action :set_sentry_user
  around_action :switch_locale

  def default_url_options
    LocalizedPath.url_options
  end

  private

  # client_limit makes Pagy write items= into every pager link, and robots.txt blocks items=.
  def pagy(*, **options)
    options[:client_limit] = nil unless params.key?(options[:limit_key] || Pagy::OPTIONS[:limit_key])
    super
  end

  def set_sentry_user
    return unless Sentry.initialized?

    Sentry.set_user(id: current_user.id, plan: current_user.plan) if user_signed_in?
  end

  def redirect_www
    return unless Rails.env.production? && request.host == "www.vantage-ledger.com"

    redirect_to request.url.sub("://www.", "://"), status: :moved_permanently, allow_other_host: true
  end

  def switch_locale(&)
    I18n.with_locale(request_locale, &)
  end

  def request_locale
    return request.path_parameters[:locale]&.to_sym || I18n.default_locale if LocalizedPath.route?(request)

    locale = (session[:locale]&.to_sym if user_signed_in?) || locale_from_browser
    I18n.available_locales.include?(locale) ? locale : I18n.default_locale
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
