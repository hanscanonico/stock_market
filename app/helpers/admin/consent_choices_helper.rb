# frozen_string_literal: true

module Admin
  module ConsentChoicesHelper
    def consent_acceptance_rate(split)
      rate = split.acceptance_rate
      return t("admin.consent_choices.index.no_rate") unless rate

      number_to_percentage(rate * 100, precision: 0)
    end
  end
end
