# frozen_string_literal: true

module RuboCop
  module Cop
    module Rails
      class JobEnqueueInLoop < Base
        MSG = "Queue these jobs in one insert: build them with `new` and pass them to `ActiveJob.perform_all_later`."
        RESTRICT_ON_SEND = %i[perform_later].freeze
        LOOPS = %i[
          each each_key each_pair each_value each_slice each_with_index each_with_object reverse_each
          find_each find_in_batches in_batches map flat_map filter_map times
        ].to_set.freeze

        def on_send(node)
          return unless node.each_ancestor(:any_block).any? { |block| LOOPS.include?(block.method_name) }

          add_offense(node.loc.selector)
        end
      end
    end
  end
end
