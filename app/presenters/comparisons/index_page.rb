# frozen_string_literal: true

module Comparisons
  class IndexPage
    PopularPair = Data.define(:pair, :sides)

    attr_reader :first, :second

    delegate :session_date, to: :returns

    def self.build(first: nil, second: nil)
      new(first: first, second: second)
    end

    def initialize(first:, second:)
      @first = first
      @second = second
    end

    def pair
      return unless first && second && first != second
      # No stock or ETF has a slash in its symbol, and the address of a pair can't hold one.
      raise ActiveRecord::RecordNotFound if "#{first}#{second}".include?("/")

      Pair.for(first, second)
    end

    # Why the two choices have no page, as an i18n key. A symbol we don't follow is left to the page's 404.
    def refusal
      return unless first && second
      return :same if first == second

      :never_together if pair.assets.size == 2 && !pair.shared_session?
    end

    def popular_pairs
      @popular_pairs ||= Pair::POPULAR.filter_map do |pair|
        sides = rows.values_at(*pair.symbols)
        PopularPair.new(pair: pair, sides: sides) if sides.all?
      end
    end

    def assets = Pair.assets.in_search_order

    private

    def rows = @rows ||= returns.rows.index_by(&:symbol)

    def returns
      @returns ||= Assets::GroupReturnsService.call(symbols: Pair::POPULAR.flat_map(&:symbols).uniq, periods: [:year])
    end
  end
end
