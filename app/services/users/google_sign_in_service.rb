# frozen_string_literal: true

module Users
  class GoogleSignInService
    Result = Data.define(:outcome, :user)

    def self.call(...)
      new(...).call
    end

    def initialize(auth:, current_user: nil, signup_source: SignupSource.direct)
      @uid = auth.uid.to_s
      @email = auth.info&.email.to_s.strip.downcase
      @email_verified = auth.extra&.raw_info&.email_verified.in?([true, "true"])
      @current_user = current_user
      @signup_source = signup_source
    end

    def call
      return connect_current_user if @current_user

      user = User.find_by(google_uid: @uid)
      return result(:signed_in, user) if user
      return result(:unverified_email) unless @email_verified && @email.present?

      user = User.find_by(email: @email)
      user ? claim(user) : sign_up
    end

    private

    def result(outcome, user = nil)
      Result.new(outcome:, user:)
    end

    def connect_current_user
      return result(:signed_in, @current_user) if @current_user.google_uid == @uid
      return result(:uid_taken, @current_user) if User.where.not(id: @current_user.id).exists?(google_uid: @uid)

      become_google_account(@current_user)
      AccountMailer.google_connected(@current_user, @email).deliver_later
      result(:connected, @current_user)
    end

    # A confirmed password account keeps its password; only an address nobody proved they own is taken over.
    def claim(user)
      return result(:email_taken) if user.confirmed?

      user.skip_confirmation!
      become_google_account(user)
      result(:signed_in, user)
    end

    # An account signs in with Google or with a password, never both: the old password stops working.
    def become_google_account(user)
      user.skip_password_change_notification!
      password = Devise.friendly_token(32)
      user.update!(google_uid: @uid, password:)
    end

    def sign_up
      user = User.new(email: @email, password: Devise.friendly_token(32), google_uid: @uid,
                      **@signup_source.user_attributes)
      user.skip_confirmation!
      user.save ? result(:signed_up, user) : result(:invalid)
    end
  end
end
