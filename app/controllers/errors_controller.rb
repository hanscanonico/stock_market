# frozen_string_literal: true

# Called by ErrorPages, not by a route: request.path is "/404" here and the address asked for is the original one.
class ErrorsController < ApplicationController
  # It would send www visitors to "/404", and browsers would remember it.
  skip_before_action :redirect_www
  # The request that failed is still the current one here, null byte included.
  skip_before_action :refuse_null_bytes

  def not_found
    @page = Errors::NotFoundPage.build(path: requested_path)
    render status: :not_found
  end

  private

  def requested_path = request.original_fullpath.split("?").first

  # Read from the address, not from its route: one that a constraint refused leaves no :locale in path_parameters.
  def request_locale
    return super if request.route_uri_pattern && !LocalizedPath.route?(request)

    LocalizedPath.locale(requested_path)
  end

  # Devise throws for a session that timed out or a locked account, and Warden isn't there any more to catch it.
  def current_user
    catch(:warden) { return super }
    nil
  end

  # A wrong address is a 404 in every browser, not the 406 that old ones get elsewhere.
  def allow_browser(**) = nil
end
