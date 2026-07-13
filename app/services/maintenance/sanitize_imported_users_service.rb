# frozen_string_literal: true

module Maintenance
  # Scrubs production-specific user data after a production database import
  # (see lib/tasks/import_production_db.rake). Live Stripe identifiers must
  # never reach the real Stripe account from development, and real password
  # hashes, emails, and Devise tokens must not live on a dev machine.
  #
  # Plans are kept as-is so pro users stay pro for local testing. Admin
  # accounts keep their email so the developer can log in as themselves.
  # Returns the number of sanitized users.
  class SanitizeImportedUsersService
    DEV_PASSWORD = "password"

    def self.call
      new.call
    end

    def call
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
            email = CASE WHEN role = 'admin' THEN email ELSE 'user-' || id || '@example.com' END
      SQL
      result.cmd_tuples
    end
  end
end
