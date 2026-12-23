# frozen_string_literal: true

module Arena
  # Not ApplicationController: the answer is shared between visitors, so it must not touch a session.
  class FeedsController < ActionController::Base
    around_action :switch_locale

    def show
      expires_in 15.minutes, public: true
      @feed = Arena::Feed.build
    end

    def default_url_options = LocalizedPath.url_options

    private

    def switch_locale(&)
      I18n.with_locale(request.path_parameters[:locale] || I18n.default_locale, &)
    end
  end
end
