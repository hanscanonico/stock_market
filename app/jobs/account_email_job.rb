# frozen_string_literal: true

# Someone waits for these emails. Each holds a link that opens an account, so its arguments are sealed in the queue and
# left out of the logs.
class AccountEmailJob < EmailDeliveryJob
  queue_as :critical
  self.log_arguments = false

  def self.seal
    key = Rails.application.key_generator.generate_key("account emails", ActiveSupport::MessageEncryptor.key_len)
    ActiveSupport::MessageEncryptor.new(key, serializer: JSON)
  end

  def serialize
    data = super
    data.merge("arguments" => [self.class.seal.encrypt_and_sign(data["arguments"])])
  end

  def deserialize(data)
    super(data.merge("arguments" => self.class.seal.decrypt_and_verify(data["arguments"].sole)))
  end
end
