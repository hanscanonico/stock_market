# frozen_string_literal: true

module Contests
  class StartService
    include Callable

    # The contest the form describes, unsaved.
    def self.draft(attributes) = new(attributes: attributes, consented: false).draft

    # +consented+: whether this browser accepted analytics. A member's contest counts as nobody's too (ADR 0008).
    def initialize(attributes:, consented:)
      @attributes = attributes
      @consented = consented
    end

    def call
      contest = draft
      if contest.save
        Funnel::TrackService.call(user: nil, consented: @consented, event: :contest_started,
                                  properties: { length: contest.length })
      end
      contest
    end

    def draft
      Contest.new(name: @attributes[:name], months: Contest::LENGTHS[@attributes[:length]], starts_on: first_day,
                  locale: I18n.locale)
    end

    private

    def first_day = Date.iso8601(@attributes[:starts_on].to_s)
  rescue Date::Error
    nil
  end
end
