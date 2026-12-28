# frozen_string_literal: true

module LaunchOfferHelper
  PAGES_WITHOUT_BAR = %w[subscriptions#new subscriptions#success
                         users/sessions#new users/registrations#new users/registrations#create].freeze

  def launch_offer_bar?
    return false if current_user&.pro? || cookies[ClosedLaunchOffer::COOKIE].present?
    return false if new_to_the_site?

    PAGES_WITHOUT_BAR.exclude?("#{controller_path}##{action_name}")
  end

  private

  # A price means nothing before the first page has said what the site does.
  def new_to_the_site? = !user_signed_in? && controller.url_from(request.referer).nil?
end
