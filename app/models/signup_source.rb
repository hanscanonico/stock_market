# frozen_string_literal: true

class SignupSource < Data.define(:source, :medium, :campaign, :landing_path)
  # Every value comes from the visitor's URL and rides in the 4 KB session cookie.
  MAX_LENGTH = 100
  DIRECT = "direct"
  REFERRAL = "referral"

  def self.direct = new(source: DIRECT, medium: nil, campaign: nil, landing_path: nil)

  def self.from_session(values)
    values ? new(**values.symbolize_keys.slice(*members)) : direct
  end

  def self.from_visit(params:, referrer:, host:, path:)
    from_campaign(params, path) || from_referrer(referrer, host, path)
  end

  def self.from_campaign(params, path)
    source = text(params["utm_source"]) or return

    new(source: source.downcase, medium: text(params["utm_medium"])&.downcase,
        campaign: text(params["utm_campaign"]), landing_path: path)
  end

  def self.from_referrer(referrer, host, path)
    referring_host = bare_host(referrer)
    return if referring_host.nil? || referring_host == bare_host("//#{host}")

    new(source: referring_host, medium: REFERRAL, campaign: nil, landing_path: path)
  end

  def self.bare_host(url)
    URI.parse(url.to_s).host&.downcase&.delete_prefix("www.")
  rescue URI::InvalidURIError
    nil
  end

  def self.text(value) = value.is_a?(String) ? value.strip.presence : nil

  private_class_method :from_campaign, :from_referrer, :bare_host, :text

  def initialize(**values)
    super(**values.transform_values { |value| value&.first(MAX_LENGTH) })
  end

  def user_attributes = to_h.transform_keys { |name| :"signup_#{name}" }
end
