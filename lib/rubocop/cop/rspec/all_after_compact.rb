# frozen_string_literal: true

module RuboCop
  module Cop
    module RSpec
      class AllAfterCompact < Base
        extend AutoCorrector

        MSG = "`all` passes on an empty list, and `compact` empties a list of nils. " \
              "Use `expect(list.compact).to be_present.and all(...)`."

        RESTRICT_ON_SEND = %i[to].freeze

        def_node_matcher :all_of_compacted, <<~PATTERN
          (send (send nil? :expect (send !nil? :compact)) :to $(send nil? :all _))
        PATTERN

        def_node_matcher :all_of_compacted_asked?, <<~PATTERN
          (send
            (send nil? :expect {
              (send (send !nil? :compact) :all? ...)
              (any_block (send (send !nil? :compact) :all?) ...)
            })
            :to (send nil? :be true))
        PATTERN

        def on_send(node)
          add_offense(node) if all_of_compacted_asked?(node)

          all_of_compacted(node) do |matcher|
            add_offense(matcher) { |corrector| corrector.insert_before(matcher, "be_present.and ") }
          end
        end
      end
    end
  end
end
