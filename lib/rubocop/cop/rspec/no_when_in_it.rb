# frozen_string_literal: true

module RuboCop
  module Cop
    module RSpec
      # Enforces that `it` descriptions do not contain the word "when".
      # Use a `context` block for conditional descriptions instead.
      #
      # @example
      #   # bad
      #   it "returns nil when category is all" do ...
      #
      #   # good
      #   context "when category is all" do
      #     it "returns nil" do ...
      #   end
      class NoWhenInIt < Base
        MSG = 'Avoid "when" in `it` description. Use a `context` block instead.'

        RESTRICT_ON_SEND = %i[it].freeze

        def on_send(node)
          description = node.first_argument
          return unless description&.str_type?
          return unless description.value.match?(/\bwhen\b/i)

          add_offense(description)
        end
      end
    end
  end
end
