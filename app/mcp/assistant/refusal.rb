# frozen_string_literal: true

module Assistant
  # Raised by a tool that did not do what it was asked: its message is the answer.
  class Refusal < StandardError
    def error? = true
  end
end
