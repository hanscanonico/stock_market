# frozen_string_literal: true

module Contests
  class StartService
    include Callable

    # +consented+: whether a visitor without an account accepted analytics (ADR 0008).
    def initialize(attributes:, user:, consented:)
      @attributes = attributes
      @user = user
      @consented = consented
    end

    def call
      contest = Contest.new(name: @attributes[:name], months: Contest::LENGTHS[@attributes[:length]],
                            starts_on: first_day, locale: I18n.locale)
      if contest.save
        Funnel::TrackService.call(user: @user, consented: @consented, event: :contest_started,
                                  properties: { length: contest.length })
      end
      contest
    end

    private

    def first_day = Date.iso8601(@attributes[:starts_on].to_s)
  rescue Date::Error
    nil
  end
end
