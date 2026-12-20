# frozen_string_literal: true

module RuboCop
  module Cop
    module Rails
      class JobQueueAs < Base
        MSG = "Route `%<job>s` to a lane with `queue_as` (config/queue.yml, docs/adr/0001-market-data-freshness.md)."

        def on_class(node)
          return unless node.parent_class
          return if queue_as_call?(node.body)

          add_offense(node.identifier, message: format(MSG, job: node.identifier.const_name))
        end

        private

        def queue_as_call?(body)
          return false if body.nil?

          body.each_node(:send).any? { |send_node| send_node.receiver.nil? && send_node.method?(:queue_as) }
        end
      end
    end
  end
end
