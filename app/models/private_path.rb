# frozen_string_literal: true

# The addresses whose token stands for an account, private on every answer, error pages included (ADR 0069).
module PrivatePath
  PATTERN = %r{\A/(?:contest(?:/|\z)|my-letter(?:/|\z)|unsubscribe/|cross-emails/(?:confirm|stop|again)/)}

  LOCALE = %r{\A/(?:#{I18n.available_locales.join('|')})(?=/|\z)}

  def self.match?(path) = normalize(path).match?(PATTERN)

  # As the router reads it: decoded, in any case, with a slash too many, a format or a language in front.
  def self.normalize(path)
    Rack::Utils.unescape_path(path.to_s).scrub("").squeeze("/").downcase.sub(LOCALE, "").sub(%r{\.[^/.]*\z}, "")
  end

  # For an error report: the address cut to its first segment, where a token can't be.
  def self.hide(request)
    address = URI(request&.url.to_s)
    request.url = address.merge("/#{address.path.split('/')[1]}").to_s if match?(address.path)
  rescue URI::InvalidURIError
    request.url = nil
  end
end
