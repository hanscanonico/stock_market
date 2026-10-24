# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Caps runs of consecutive full-line comments at `Max` lines; `=begin`/`=end` blocks are always offenses.
      # Magic comments, `rubocop:` directives and the shebang neither count nor join blocks.
      class CommentBlockLength < Base
        MSG = "Comment block is too long [%<length>d/%<max>d]. Keep only what the code cannot say."
        MSG_BLOCK = "Avoid `=begin`/`=end` comments."

        DIRECTIVE_PATTERN = /\A#\s*rubocop\s*:/

        def on_new_investigation
          blocks.each do |block|
            next if block.size <= max

            range = block.first.source_range.join(block.last.source_range)
            add_offense(range, message: format(MSG, length: block.size, max: max))
          end
        end

        private

        def blocks
          processed_source.comments.each_with_object([]) do |comment, runs|
            next add_offense(comment, message: MSG_BLOCK) if comment.document?
            next unless countable?(comment)

            if runs.last && runs.last.last.loc.line == comment.loc.line - 1
              runs.last << comment
            else
              runs << [comment]
            end
          end
        end

        def countable?(comment)
          full_line?(comment) && !exempt?(comment)
        end

        def full_line?(comment)
          processed_source.lines[comment.loc.line - 1][0...comment.loc.column].strip.empty?
        end

        def exempt?(comment)
          text = comment.text
          (comment.loc.line == 1 && text.start_with?("#!")) ||
            text.match?(DIRECTIVE_PATTERN) ||
            MagicComment.parse(text).any?
        end

        def max
          cop_config.fetch("Max", 2)
        end
      end
    end
  end
end
