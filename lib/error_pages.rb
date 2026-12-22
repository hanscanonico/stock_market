# frozen_string_literal: true

# People get our own page for a wrong address. Files, JSON and every other error keep the static answers in public/.
class ErrorPages
  STATIC = ActionDispatch::PublicExceptions.new(Rails.public_path)

  def self.call(env)
    return STATIC.call(env) unless wrong_address?(ActionDispatch::Request.new(env))

    begin
      ErrorsController.action(:not_found).call(env)
    rescue StandardError => e
      report(e)
      STATIC.call(env)
    end
  end

  # Browsers name text/html; scripts and link checkers send */* or nothing.
  def self.wrong_address?(request)
    request.path_info == "/404" && request.format&.html? && request.get_header("HTTP_ACCEPT").to_s.include?("text/html")
  end

  def self.report(error)
    Rails.logger.error("ErrorPages: the page for a wrong address failed: #{error.class}: #{error.message}")
    Sentry.capture_exception(error)
  end
  private_class_method :wrong_address?, :report
end
