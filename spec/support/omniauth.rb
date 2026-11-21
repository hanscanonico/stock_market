# frozen_string_literal: true

OmniAuth.config.test_mode = true
OmniAuth.config.logger = Logger.new(IO::NULL)

module GoogleAuthHelpers
  def google_auth(uid: "google-uid-1", email: "ada@example.com", email_verified: true)
    OmniAuth::AuthHash.new(provider: "google_oauth2", uid:, info: { email: },
                           extra: { raw_info: { email_verified: } })
  end

  def mock_google_auth(**)
    OmniAuth.config.mock_auth[:google_oauth2] = google_auth(**)
  end
end

RSpec.configure do |config|
  config.include GoogleAuthHelpers
  config.after { OmniAuth.config.mock_auth[:google_oauth2] = nil }
end
