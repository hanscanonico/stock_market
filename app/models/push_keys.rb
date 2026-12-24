# frozen_string_literal: true

# The key pair that signs our notifications. Derived from the app's secret, so that there is no other one to keep:
# changing it ends every subscription (ADR 0033).
module PushKeys
  CURVE = OpenSSL::PKey::EC::Group.new("prime256v1")
  # Push services write there if our notifications cause them trouble.
  CONTACT = "mailto:support@vantage-ledger.com"

  module_function

  def vapid = { subject: CONTACT, public_key: public_key, private_key: private_key }

  # As a browser takes it, without padding.
  def public_key = Base64.urlsafe_encode64(CURVE.generator.mul(scalar).to_octet_string(:uncompressed), padding: false)
  def private_key = Base64.urlsafe_encode64(scalar.to_s(2).rjust(32, "\0"), padding: false)

  def scalar
    seed = Rails.application.key_generator.generate_key("web push notifications", 48)
    (OpenSSL::BN.new(seed, 2) % (CURVE.order - 1)) + 1
  end
end
