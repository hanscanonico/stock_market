# frozen_string_literal: true

# One inbox, whatever spelling of its address a form is given, as a keyed hash that never gives the address back.
module Mailbox
  # Gmail ignores the dots of the name, and every provider of note what follows a "+".
  DOTLESS_DOMAINS = { "googlemail.com" => "gmail.com", "gmail.com" => "gmail.com" }.freeze

  def self.digest(email) = OpenSSL::HMAC.hexdigest("SHA256", key, normalize(email))

  def self.normalize(email)
    name, domain = email.split("@")
    name = name.split("+").first
    domain = DOTLESS_DOMAINS.fetch(domain, domain)
    name = name.delete(".") if DOTLESS_DOMAINS.value?(domain)
    "#{name}@#{domain}"
  end

  def self.key = Rails.application.key_generator.generate_key("mailbox_digest", 32)
end
