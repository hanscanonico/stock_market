# frozen_string_literal: true

module Linters
  # Style/CommentBlockLength for the files RuboCop never reads: CSS, JS, ERB and bin/ scripts.
  class CommentBlocks
    MAX = 2
    GLOBS = %w[app/**/*.css app/**/*.js app/**/*.erb bin/*].freeze
    SKIPPED = %w[app/assets/stylesheets/tom-select.min.css].freeze

    Syntax = Data.define(:line_prefix, :blocks)
    Offense = Data.define(:path, :line, :length) do
      def to_s = "#{path}:#{line}: comment block is too long [#{length}/#{MAX}]. Keep only what the code cannot say."
    end

    SYNTAXES = {
      ".css" => Syntax.new(line_prefix: nil, blocks: { "/*" => "*/" }),
      ".js" => Syntax.new(line_prefix: "//", blocks: { "/*" => "*/" }),
      ".erb" => Syntax.new(line_prefix: nil, blocks: { "<%#" => "%>", "<!--" => "-->" }),
      "" => Syntax.new(line_prefix: "#", blocks: {})
    }.freeze

    def self.call(paths = nil, root: Dir.pwd)
      paths ||= GLOBS.flat_map { |glob| Dir.glob(glob, base: root) }
      (paths - SKIPPED).sort.flat_map { |path| new(path, File.read(File.join(root, path))).offenses }
    end

    def initialize(path, source)
      @path = path
      @source = source
      @syntax = SYNTAXES[File.extname(path)]
    end

    def offenses
      return [] unless @syntax

      comment_runs.filter_map do |first_line, length|
        Offense.new(path: @path, line: first_line, length: length) if length > MAX
      end
    end

    private

    def comment_runs
      @closer = nil
      runs = []
      @source.each_line.with_index(1) do |line, number|
        next unless comment_only?(line, number)

        runs.last&.sum == number ? runs.last[1] += 1 : runs << [number, 1]
      end
      runs
    end

    def comment_only?(line, number)
      return false if exempt?(line, number)
      return true if @closer && close_block(line).strip.empty?

      stripped = line.strip
      return true if @syntax.line_prefix && stripped.start_with?(@syntax.line_prefix)

      opener = @syntax.blocks.keys.find { |token| stripped.start_with?(token) }
      return false unless opener

      @closer = @syntax.blocks[opener]
      close_block(stripped.delete_prefix(opener)).strip.empty?
    end

    def close_block(text)
      index = text.index(@closer)
      return "" unless index

      rest = text[(index + @closer.size)..]
      @closer = nil
      rest
    end

    def exempt?(line, number)
      return false unless @syntax.line_prefix == "#"

      (number == 1 && line.start_with?("#!")) || line.start_with?("# frozen_string_literal:")
    end
  end
end
