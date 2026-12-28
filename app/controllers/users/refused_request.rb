# frozen_string_literal: true

module Users
  # What Devise answers to a visitor who asks for a member's page, and once to a member whose session has expired.
  class RefusedRequest < Devise::FailureApp
    include HoveredLinks

    SIGNED_OUT_PAGES = %w[/users/sign_in /users/sign_up /users/password].freeze

    # Nobody reads the answer to a hovered link yet. Without content, Turbo asks again at the click, except for a part
    # of the page.
    def respond
      return super if !hovered? || request.headers["Turbo-Frame"].present?

      request.session_options[:skip] = true
      self.status = :no_content
      self.response_body = ""
    end

    private

    # Coming back to one of these after signing in only says that one is signed in already.
    def store_location!
      super unless attempted_path&.start_with?(*SIGNED_OUT_PAGES)
    end
  end
end
