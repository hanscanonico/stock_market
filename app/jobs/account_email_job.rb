# frozen_string_literal: true

# Someone waits for these emails. Many hold a link that opens an account, so their arguments are sealed in the queue and
# left out of the logs.
class AccountEmailJob < EmailDeliveryJob
  # A new link of these ends the one before it.
  LINKS = { "reset_password_instructions" => :reset_password_token, "unlock_instructions" => :unlock_token }.freeze

  queue_as :notifications
  queue_with_priority(-1)
  self.log_arguments = false
  self.enqueue_after_transaction_commit = true

  def self.seal
    key = Rails.application.key_generator.generate_key("account emails", ActiveSupport::MessageEncryptor.key_len)
    ActiveSupport::MessageEncryptor.new(key, serializer: JSON)
  end

  def perform(_mailer, email, _delivery, args:, **)
    super unless ended?(email, *args)
  end

  def serialize
    data = super
    data.merge("arguments" => [self.class.seal.encrypt_and_sign(data["arguments"])])
  end

  def deserialize(data)
    super(data.merge("arguments" => self.class.seal.decrypt_and_verify(data["arguments"].sole)))
  end

  private

  def ended?(email, user, token = nil, *)
    link = LINKS[email]
    link.present? && user[link] != Devise.token_generator.digest(User, link, token)
  end
end
