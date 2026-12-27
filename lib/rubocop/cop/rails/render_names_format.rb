# frozen_string_literal: true

module RuboCop
  module Cop
    module Rails
      class RenderNamesFormat < Base
        MSG = "Name the format, `formats: :html`: a request for any other one answers 500 (or use `respond_to`)."
        RESTRICT_ON_SEND = %i[render].freeze
        # With one of these, Rails looks for no template.
        CONTENT_KEYS = %i[json xml js plain html body inline file turbo_stream renderable].freeze

        def on_send(node)
          return if node.receiver || unreadable?(node)
          return if option_keys(node).intersect?([:formats, *CONTENT_KEYS])
          return if node.each_ancestor(:any_block).any? { |block| block.method?(:respond_to) }

          add_offense(node.loc.selector)
        end

        private

        # A variable may hold options or an object that renders itself, and a double splat may hold the format.
        def unreadable?(node)
          node.arguments.any? { |argument| !argument.type?(:sym, :str, :dstr, :hash, :block_pass) } ||
            options(node)&.children&.any?(&:kwsplat_type?)
        end

        def option_keys(node)
          options(node)&.keys.to_a.select(&:sym_type?).map(&:value)
        end

        def options(node) = node.arguments.find(&:hash_type?)
      end
    end
  end
end
