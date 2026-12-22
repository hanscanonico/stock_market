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

  def request_locale = LocalizedPath.locale(requested_path)

  # A wrong address is a 404 in every browser, not the 406 that old ones get elsewhere.
  def allow_browser(**) = nil
end
