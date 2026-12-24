# frozen_string_literal: true

# Stubbing Sentry.initialized? shows in every thread, a browser's late request included, but leaves Sentry without
# the hub it then calls. This one has no DSN, so it sends nothing.
module SilentSentryHub
  def clone_hub_to_current_thread
    super || (Sentry::Hub.new(Sentry::Client.new(Sentry::Configuration.new), Sentry::Scope.new) if initialized?)
  end
end

Sentry.singleton_class.prepend(SilentSentryHub)
