# frozen_string_literal: true

# Devise dates its cookie again only when a session starts, and many browsers keep the same one for months.
Warden::Manager.after_set_user(only: :fetch, scope: :user) do |user, warden, _options|
  browser = Devise::Hooks::Proxy.new(warden)
  visit = !warden.env["devise.skip_trackable"]
  browser.remember_me(user) if visit && browser.remember_me_is_active?(user)
end
