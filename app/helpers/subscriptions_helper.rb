# frozen_string_literal: true

module SubscriptionsHelper
  # A prefetched page is shown without a second request, so a click after hovering would never count as a paywall view.
  def paywall_link_to(name = nil, **options, &)
    options[:data] = { turbo_prefetch: false, **options.fetch(:data, {}) }
    return link_to(new_subscription_path, options, &) if block_given?

    link_to(name, new_subscription_path, options)
  end
end
