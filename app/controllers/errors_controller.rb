# frozen_string_literal: true

# Called by ErrorPages, not by a route: request.path is "/404" here and the address asked for is the original one.
class ErrorsController < ApplicationController
  # It would send www visitors to "/404", and browsers would remember it.
  skip_before_action :redirect_www
  # The request that failed is still the current one here, null byte included.
  skip_before_action :refuse_null_bytes

  helper_method :again_url

  def not_found
    @page = Errors::NotFoundPage.build(path: requested_path)
    answer :not_found
  end

  def failed
    answer :internal_server_error
  end

  def too_many_requests
    @wait = request.get_header(ErrorPages::WAIT)
    answer :too_many_requests
  end

  private

  # Turbo still asks for streams once a form went through and leads to a page: a message would say that the form failed.
  def answer(status) = render(status:, formats: (:html if page_asked_for?))

  def requested_path = request.original_fullpath.split("?").first

  # The error page itself is always asked for with GET.
  def requested_method = request.get_header("action_dispatch.original_request_method")

  # A link can't send a form again: it leads back to the page that has the form.
  def again_url
    page_asked_for? ? request.original_url : (url_from(request.referer) || root_url)
  end

  def page_asked_for? = %w[GET HEAD].include?(requested_method)

  # Read from the address, not from its route: one that a constraint refused leaves no :locale in path_parameters.
  def request_locale
    return super unless address_in_a_language?

    LocalizedPath.locale(requested_path)
  end

  def address_in_a_language?
    return LocalizedPath.route?(request) if request.route_uri_pattern

    !LocalizedPath.same_in_every_language?(requested_path, method: requested_method)
  end

  # Devise throws for a session that timed out or a locked account, and Warden isn't there any more to catch it.
  def current_user
    catch(:warden) { return super }
    nil
  end

  # A wrong address is a 404 in every browser, not the 406 that old ones get elsewhere.
  def allow_browser(**) = nil
end
