# frozen_string_literal: true

# Made from secret_key_base, which every environment holds already, so no credentials need keys of their own
# (docs/adr/0049-letters-to-yourself.md). A new secret_key_base makes the encrypted columns unreadable.
ActiveSupport.on_load(:active_record_encryption) do
  keys = Rails.application.key_generator
  %i[primary_key deterministic_key key_derivation_salt].each do |name|
    config.public_send(:"#{name}=", keys.generate_key("active_record_encryption/#{name}", 32).unpack1("H*"))
  end
end
