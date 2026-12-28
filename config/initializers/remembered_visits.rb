# frozen_string_literal: true

# In place of Devise's extend_remember_period. That one takes the requests of an open page for visits, and misses those
# of a browser that keeps its session for months.
Warden::Manager.after_set_user(scope: :user) do |user, warden, _options|
  browser = Devise::Hooks::Proxy.new(warden)
  visit = !warden.env["devise.skip_trackable"]
  browser.remember_me(user) if visit && browser.remember_me_is_active?(user)
end
