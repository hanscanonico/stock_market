# frozen_string_literal: true

module Assistant
  module Formatting
    private

    def rounded(value) = value&.to_f&.round(2)
    def helpers = ApplicationController.helpers
  end
end
