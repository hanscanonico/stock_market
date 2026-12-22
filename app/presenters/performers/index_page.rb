# frozen_string_literal: true

module Performers
  class IndexPage
    def self.build
      new
    end

    delegate :session_date, :periods, to: :result

    def year = (session_date || Date.current).year

    private

    def result
      @result ||= Assets::PerformersService.call
    end
  end
end
