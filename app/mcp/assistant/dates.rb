# frozen_string_literal: true

module Assistant
  module Dates
    DATE = { type: "string", description: "A date such as 2026-03-31" }.freeze

    private

    def date(typed)
      raise Date::Error unless typed.match?(/\A\d{4}-\d\d-\d\d\z/)

      Date.iso8601(typed)
    rescue Date::Error
      raise Refusal, I18n.t("assistant.not_a_date", typed: typed, example: Date.current.iso8601)
    end

    def refuse_reversed(first, last)
      return if first.nil? || first <= last

      raise Refusal, I18n.t("assistant.dates_reversed", from: first.iso8601, to: last.iso8601)
    end
  end
end
