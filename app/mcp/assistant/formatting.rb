# frozen_string_literal: true

module Assistant
  module Formatting
    private

    # Adding zero makes 0.0 of the -0.0 that a tiny loss rounds to.
    def rounded(value) = value && (value.to_f.round(2) + 0.0)
    def helpers = ApplicationController.helpers
  end
end
