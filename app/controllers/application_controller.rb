# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include Pagy::Method
  include AnalyticsConsent
  include ClosedLaunchOffer
  include ExpiredSessions
  include HoveredLinks
  include SignupAttribution
  include StaleForms
  include WantedProTrial
  include WholeIndexNames

  # Safari 16.4 is the first with import maps. Chrome 109 and Firefox 115 are the last for Windows 7.
  allow_browser versions: { safari: 16.4, chrome: 109, firefox: 115, opera: 95, ie: false }, unless: :page_preview?

  # The "&amp;" of a link, as a robot that doesn't decode HTML sends it: part of the name of the next parameter.
  ESCAPED_AMPERSANDS = /(?<=[?&])(?:amp(?:;|%3B))+/i

  default_form_builder ApplicationFormBuilder
  helper_method :visit_locale

  helper_method :private_link?

  rescue_from Pagy::RangeError, with: :redirect_to_first_page

  prepend_before_action :refuse_null_bytes
  before_action :redirect_www
  before_action :keep_private, if: :private_link?
  before_action :redirect_escaped_ampersands
  before_action :set_sentry_user
  before_action :remember_visit_language
  around_action :switch_locale
  before_action :remember_account_language
  # In the links of our emails: their readers have an account, so they sign in rather than up.
  before_action -> { authenticate_user! }, if: -> { params[:member] == "true" }

  def default_url_options
    LocalizedPath.url_options
  end

  private

  # A page whose address stands for an account: no analytics, and no address given to the pages it links to. Read from
  # the address asked for, which an error page keeps.
  def private_link? = PrivatePath.match?(request.original_fullpath.split("?").first)

  def keep_private
    no_store
    response.headers["X-Robots-Tag"] = "noindex"
  end

  # What Apple Messages, Teams or Google fetch a page with, to show its title or icon, claims to be an old browser.
  def page_preview?
    request.user_agent.to_s.match?(/externalhit|preview|google/i)
  end

  # PostgreSQL text can't hold a null byte: a query given one raises, and only scanners send them.
  def refuse_null_bytes
    raise ActiveRecord::RecordNotFound, "Null byte in the address" if null_byte?(request.path_parameters)
    return unless null_byte?(request.query_parameters) || null_byte?(request.request_parameters)

    raise ActionController::BadRequest, "Null byte in the parameters"
  end

  def null_byte?(value)
    case value
    when String then value.include?("\0")
    when Array then value.any? { |item| null_byte?(item) }
    when Hash then null_byte?(value.to_a)
    end
  end

  def pagy(*, **) = super(*, **, raise_range_error: true)

  # An empty page would say that the list has nothing in it. The locale is already reset when a rescue handler runs.
  def redirect_to_first_page(error)
    query = request.query_parameters.except(error.pagy.options[:page_key])
    redirect_to url_for(**request.path_parameters, params: query)
  end

  # Signing in from here opens +page+, unless one that needed an account is waiting.
  def return_after_sign_in(page)
    waiting = session[stored_location_key_for(:user)]
    return if hovered? || (waiting && return_mark(waiting) != session[:suggested_return])

    session[:suggested_return] = return_mark(store_location_for(:user, page))
  end

  # The session cookie has no room for a page written twice.
  def return_mark(page) = Digest::SHA256.hexdigest(page).first(8)

  def set_sentry_user
    return unless Sentry.initialized?

    Sentry.set_user(id: current_user.id, plan: current_user.plan) if user_signed_in?
  end

  def redirect_www
    return unless Rails.env.production? && request.host == "www.vantage-ledger.com"

    redirect_to request.url.sub("://www.", "://"), status: :moved_permanently, allow_other_host: true
  end

  # Page links repeat the parameters they are given, so each page would make new addresses without end.
  def redirect_escaped_ampersands
    return unless request.get? && request.original_url.match?(ESCAPED_AMPERSANDS)

    redirect_to request.original_url.gsub(ESCAPED_AMPERSANDS, ""), status: :moved_permanently
  end

  def switch_locale(&)
    I18n.with_locale(request_locale, &)
  end

  def request_locale
    return request.path_parameters[:locale]&.to_sym || I18n.default_locale if LocalizedPath.route?(request)

    current_user&.locale || visit_locale || I18n.default_locale
  end

  # Accounts opened before users.locale, or with Google. On a public page, the address chose the language.
  def remember_account_language
    return if LocalizedPath.route?(request) || current_user.nil? || current_user.locale

    current_user.update!(locale: visit_locale)
  end

  # A page with one address for every language follows the page that has the link to it. An address without /fr is no
  # choice of English by itself: visitors from every country land on one.
  def remember_visit_language
    page = url_from(request.referer) unless LocalizedPath.route?(request)
    locale = LocalizedPath.chosen_locale(URI(page).path) if page
    session[:locale] = locale.to_s if locale && (locale != I18n.default_locale || session.key?(:locale))
  end

  def visit_locale = session[:locale] || locale_from_browser

  # "de-FR, en;q=0.9" asks for German, then English: the FR is a country.
  def locale_from_browser
    entries = request.env["HTTP_ACCEPT_LANGUAGE"].to_s.split(",")
    languages = entries.filter_map { |entry| entry[/\A\s*([a-z]+)/i, 1]&.downcase&.to_sym }
    (languages & I18n.available_locales).first
  end
end
