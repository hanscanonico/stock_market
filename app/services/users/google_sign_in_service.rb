# frozen_string_literal: true

module Users
  class GoogleSignInService
    Result = Data.define(:outcome, :user)

    def self.call(...)
      new(...).call
    end

    def initialize(auth:, current_user: nil)
      @uid = auth.uid.to_s
      @email = auth.info&.email.to_s.strip.downcase
      @email_verified = auth.extra&.raw_info&.email_verified.in?([true, "true"])
      @current_user = current_user
    end

    def call
      return connect_current_user if @current_user

      user = User.find_by(google_uid: @uid)
      return result(:signed_in, user) if user
      return result(:unverified_email) unless @email_verified && @email.present?

      user = User.find_by(email: @email)
      user ? link(user) : sign_up
    end

    private

    def result(outcome, user = nil)
      Result.new(outcome:, user:)
    end

    def connect_current_user
      return result(:uid_taken, @current_user) if User.where.not(id: @current_user.id).exists?(google_uid: @uid)

      become_google_account(@current_user)
      result(:connected, @current_user)
    end

    def link(user)
      user.skip_confirmation! unless user.confirmed?
      become_google_account(user)
      result(:linked, user)
    end

    # An account signs in with Google or with a password, never both: the old password stops working.
    def become_google_account(user)
      password = Devise.friendly_token(32)
      user.update!(google_uid: @uid, password:, password_confirmation: password)
    end

    def sign_up
      user = User.new(email: @email, password: Devise.friendly_token(32), google_uid: @uid)
      user.skip_confirmation!
      user.save ? result(:signed_up, user) : result(:invalid)
    end
  end
end
