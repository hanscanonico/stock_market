# frozen_string_literal: true

# What a browser and Turbo send with a form that isn't a GET, and the message that comes back when it fails.
module TurboForms
  ACCEPTED = "text/vnd.turbo-stream.html, text/html, application/xhtml+xml"
  THIS_SITE = { "Origin" => "http://www.example.com" }.freeze

  def by_browser(**headers) = { **THIS_SITE, **headers }
  def by_turbo(**headers) = by_browser("Accept" => ACCEPTED, **headers)

  def error_message
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    response.parsed_body.at_css("turbo-stream[action=update][target=toast_container] .toast-error span")
  end
end

RSpec.configure { |config| config.include TurboForms, type: :request }
