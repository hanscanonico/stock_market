# frozen_string_literal: true

require "prism"

module Linters
  # Every small way to break the given lines of a Ruby source, one at a time. `bin/break_lines` runs the specs on each.
  class LineBreaks < Prism::Visitor
    Break = Data.define(:line, :from, :to, :source)

    SWAPS = { ">" => ">=", ">=" => ">", "<" => "<=", "<=" => "<", "==" => "!=", "!=" => "==", "+" => "-", "-" => "+",
              "any?" => "none?", "none?" => "any?", "positive?" => "negative?", "negative?" => "positive?",
              "min" => "max", "max" => "min", "min_by" => "max_by", "max_by" => "min_by",
              "first" => "last", "last" => "first" }.freeze

    def self.call(source, lines)
      new(source, lines).breaks
    end

    def initialize(source, lines)
      super()
      @source = source.b
      @encoding = source.encoding
      @lines = lines.to_set
      @breaks = []
    end

    def breaks
      visit(Prism.parse(@source.dup.force_encoding(@encoding)).value)
      @breaks.uniq(&:source).sort_by(&:line)
    end

    def visit_call_node(node)
      swap = SWAPS[node.name.to_s]
      replace(node.message_loc, swap) if swap && node.receiver && node.message_loc
      super
    end

    def visit_and_node(node)
      replace(node.operator_loc, "||") if node.operator_loc.slice == "&&"
      super
    end

    def visit_or_node(node)
      replace(node.operator_loc, "&&") if node.operator_loc.slice == "||"
      super
    end

    def visit_if_node(node)
      negate(node.predicate)
      super
    end

    def visit_unless_node(node)
      negate(node.predicate)
      super
    end

    def visit_integer_node(node)
      replace(node.location, (node.value + 1).to_s)
      super
    end

    def visit_def_node(node)
      drop_statements(node.body)
      super
    end

    private

    # The last statement is the method's answer, which the other breaks change.
    def drop_statements(body)
      return unless body.is_a?(Prism::StatementsNode)

      body.body[..-2].each { |statement| replace(statement.location, "nil") }
    end

    def negate(predicate) = replace(predicate.location, "!(#{predicate.slice})")

    def replace(location, text)
      return unless @lines.include?(location.start_line)

      broken = @source.dup
      broken.bytesplice(location.start_offset, location.length, text.b)
      from, to = [location.slice, text].map { |code| code.lines.first.strip }
      @breaks << Break.new(line: location.start_line, from: from, to: to, source: broken.force_encoding(@encoding))
    end
  end
end
