# frozen_string_literal: true

module Arena
  class FeedsController < ApplicationController
    def show
      expires_in 15.minutes, public: true
      @feed = Arena::Feed.build
    end
  end
end
