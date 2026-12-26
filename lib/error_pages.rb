# frozen_string_literal: true

# People get the site's own page when something goes wrong. Files, JSON and other errors keep the answers in public/.
class ErrorPages
  STATIC = ActionDispatch::PublicExceptions.new(Rails.public_path)
  PAGES = { "/404" => :not_found, "/429" => :too_many_requests, "/500" => :failed }.freeze
  # Where what raised the error can leave the seconds to wait before another try.
  WAIT = "error_pages.wait"

  def self.call(env)
    page = PAGES[env["PATH_INFO"]]
    status, headers, body = (page && drawn(page, env)) || STATIC.call(env)
    headers = headers.merge("retry-after" => env[WAIT].to_s) if env[WAIT]
    [status, headers, body]
  end

  def self.drawn(page, env)
    request = ActionDispatch::Request.new(env)
    ErrorsController.action(page).call(env) if read_by_a_person?(request) && !without_database?(request)
  rescue StandardError => e
    report(page, e)
    nil
  end

  # Browsers name text/html; scripts and link checkers send */* or nothing.
  def self.read_by_a_person?(request)
    request.get_header("HTTP_ACCEPT").to_s.include?("text/html") && request.format&.html?
  end

  # The site's page reads the database too: it would wait for a connection as long as the one that failed.
  def self.without_database?(request)
    request.get_header("action_dispatch.exception").is_a?(ActiveRecord::ConnectionNotEstablished)
  end

  def self.report(page, error)
    Rails.logger.error("ErrorPages: #{page} could not be drawn: #{error.class}: #{error.message}")
    Sentry.capture_exception(error)
  end
  private_class_method :drawn, :read_by_a_person?, :without_database?, :report
end
