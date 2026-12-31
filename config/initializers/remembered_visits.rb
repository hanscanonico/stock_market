# frozen_string_literal: true

# Loaded first, so that it ends an expired session before that counts as a visit.
require "devise/hooks/timeoutable"

# In place of Devise's extend_remember_period. That one takes the requests of an open page for visits, and misses those
# of a browser that keeps its session for months.
Warden::Manager.after_set_user(scope: :user) do |user, warden, _options|
  next if warden.env["devise.skip_trackable"]

  browser = Devise::Hooks::Proxy.new(warden)
  browser.remember_me(user) if browser.remember_me_is_active?(user)
  user.record_visit
end
