# frozen_string_literal: true

module LaunchOfferHelper
  CLOSED_COOKIE = :launch_offer_closed

  PAGES_WITHOUT_BAR = %w[subscriptions#new subscriptions#success subscriptions#cancel
                         devise/sessions#new users/registrations#new users/registrations#create].freeze

  def launch_offer_bar?
    return false if current_user&.pro? || cookies[CLOSED_COOKIE].present?

    PAGES_WITHOUT_BAR.exclude?("#{controller_path}##{action_name}")
  end
end
