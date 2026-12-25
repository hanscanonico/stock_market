# frozen_string_literal: true

module Maintenance
  # Live Stripe ids must never reach Stripe from development. Plans are kept for local testing, and admin
  # emails so the developer can log in as themselves.
  class SanitizeImportedUsersService
    DEV_PASSWORD = "password"

    def self.call
      new.call
    end

    def call
      PushSubscription.delete_all
      connection = ActiveRecord::Base.connection
      digest = connection.quote(Devise::Encryptor.digest(User, DEV_PASSWORD))
      result = connection.execute(<<~SQL.squish)
        UPDATE users
        SET stripe_customer_id = NULL,
            stripe_subscription_id = NULL,
            encrypted_password = #{digest},
            reset_password_token = NULL,
            reset_password_sent_at = NULL,
            confirmation_token = NULL,
            unlock_token = NULL,
            locked_at = NULL,
            failed_attempts = 0,
            unconfirmed_email = NULL,
            google_uid = NULL,
            email = CASE WHEN role = 'admin' THEN email ELSE 'user-' || id || '@example.com' END
      SQL
      result.cmd_tuples
    end
  end
end
