# frozen_string_literal: true

module Users
  class PasswordsController < Devise::PasswordsController
    def update
      super do |user|
        user.update!(google_uid: nil) if user.errors.empty? && user.google_connected?
      end
    end
  end
end
