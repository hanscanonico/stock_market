# frozen_string_literal: true

# In place of Devise's extend_remember_period, which renews its cookie only as a session starts, though many browsers
# keep one for months, and also for the requests that an open page makes on its own.
Warden::Manager.after_set_user(scope: :user) do |user, warden, _options|
  browser = Devise::Hooks::Proxy.new(warden)
  visit = !warden.env["devise.skip_trackable"]
  browser.remember_me(user) if visit && browser.remember_me_is_active?(user)
end
