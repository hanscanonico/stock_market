# frozen_string_literal: true

module Assistant
  # A question we can't answer for want of the asset it names, which is an answer in itself.
  class NotFound < Refusal
    def error? = false
  end
end
