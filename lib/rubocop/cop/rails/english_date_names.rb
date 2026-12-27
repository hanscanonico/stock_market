# frozen_string_literal: true

module RuboCop
  module Cop
    module Rails
      class EnglishDateNames < Base
        MSG = "`strftime` writes this in English in every locale. " \
              "Use `I18n.l` (`l` in views and helpers) with `%B`, `%b` or numbers."
        RESTRICT_ON_SEND = %i[strftime].freeze
        # Month and day names, AM and PM, and the composite directives that hold one.
        ENGLISH_DIRECTIVES = /%[-_0^#]*\d*(?:Ec|[ABabhPpcrv+])/

        def on_send(node)
          add_offense(node.loc.selector) if literals(node.first_argument).any? { |text| english_name?(text) }
        end
        alias on_csend on_send

        private

        def literals(format)
          return [] unless format&.type?(:str, :dstr)

          (format.str_type? ? [format] : format.each_child_node(:str)).map(&:value)
        end

        def english_name?(text) = text.gsub("%%", "").match?(ENGLISH_DIRECTIVES)
      end
    end
  end
end
