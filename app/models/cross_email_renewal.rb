# frozen_string_literal: true

# The button "tell me about the next one too" of an email at a cross, sent once its address is deleted: the token
# carries the address, encrypted, so that the link shows it to nobody. No stop can reach it, so it lasts a month.
CrossEmailRenewal = Data.define(:email, :symbol, :locale) do
  def self.from_token(token)
    values = encryptor.decrypt_and_verify(token.to_s, purpose: :cross_email_renewal)
    new(**values.symbolize_keys.slice(*members)) if values.is_a?(Hash)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    nil
  end

  def self.encryptor
    key = Rails.application.key_generator.generate_key("cross_email_renewal", ActiveSupport::MessageEncryptor.key_len)
    ActiveSupport::MessageEncryptor.new(key, url_safe: true)
  end

  def self.for(cross_email)
    new(email: cross_email.email, symbol: cross_email.asset.symbol, locale: cross_email.locale)
  end

  def token = self.class.encryptor.encrypt_and_sign(to_h, purpose: :cross_email_renewal, expires_in: 30.days)

  def asset = Asset.find_by(symbol: symbol)
end
