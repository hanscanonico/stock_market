# frozen_string_literal: true

module Markets
  # One market of each kind, best first.
  class Ranking
    SYMBOLS = %w[^SP500TR EFA EEM AGG GC=F CL=F BTC-USD].freeze

    attr_reader :rows

    def initialize(groups)
      @rows = groups.flat_map(&:rows).select { |row| SYMBOLS.include?(row.symbol) }.sort_by { |row| -row.change }
    end

    def bars = @bars ||= Charts::Bars.new(rows.map(&:change))
  end
end
