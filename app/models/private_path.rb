# frozen_string_literal: true

# The addresses whose token stands for an account, private on every answer, error pages included (ADR 0069).
module PrivatePath
  PATTERN = %r{\A/(?:contest(?:/|\z)|my-letter(?:/|\z)|unsubscribe/|cross-emails/(?:confirm|stop|again)/)}

  def self.match?(path) = path.to_s.match?(PATTERN)

  # For an error report: the address cut to its first segment, where a token can't be.
  def self.hide(request)
    address = URI(request&.url.to_s)
    request.url = address.merge("/#{address.path.split('/')[1]}").to_s if match?(address.path)
  rescue URI::InvalidURIError
    request.url = nil
  end
end
