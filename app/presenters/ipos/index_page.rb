# frozen_string_literal: true

module Ipos
  class IndexPage
    # The listing the page opens on, while it is young enough to be set beside the others.
    FEATURED = "SPCX"
    # Sessions: a month, six months, a year, three years and five.
    HORIZONS = AgesService::POINTS
    LISTED_HORIZONS = [126, 252, 756].freeze
    SORTS = ["name", "first_day", "offer", "first_close", *LISTED_HORIZONS.map(&:to_s), "since"].freeze
    # The first day goes under the name, its sort link under the name's.
    COLUMNS = (SORTS - %w[name first_day]).freeze
    # Columns left out on a phone.
    WIDE_ONLY = %w[offer first_close].freeze

    # Where +listing+ stands beside the +earlier+ ones at its own age.
    Standing = Data.define(:listing, :earlier) do
      delegate :age, :last_date, to: :listing

      def change = listing.last_growth - 1
      def index_change = listing.last_index_growth - 1
      def changes = earlier.map { it.at(age) - 1 }
      def better = changes.count { it > change }
      def middle = Median.of(changes)
    end

    # A stock asked for that the page can't set beside the others: +reason+ is :not_ready (its first close isn't
    # stored yet), :old (five years or more) or :unlisted.
    Unshown = Data.define(:name, :reason)

    Horizon = Data.define(:sessions, :changes, :index_changes) do
      def count = changes.size
      def higher = EventOutcome.of(changes).rise_share
      def middle = Median.of(changes)
      def ahead = EventOutcome.of(changes.zip(index_changes).map { |change, index| change - index }).rise_share
    end

    def self.build(stock: nil, sort: nil) = new(stock: stock, sort: sort)

    # Where its page shows the stock of +symbol+: beside the others while young enough, else in the list.
    def self.place_of(symbol)
      entry = IpoList::ENTRIES[symbol]
      entry && (entry.young? ? { stock: symbol } : { anchor: "list" })
    end

    def initialize(stock:, sort:)
      @stock = stock if stock.is_a?(String)
      @sort = SORTS.include?(sort) ? sort : "first_day"
    end

    attr_reader :sort

    def listings = @listings ||= AgesService.call
    def last_date = @last_date ||= listings.map(&:last_date).max

    def stopped_on(listing)
      listing.last_date if listing.last_date < last_date
    end

    def name_of(listing) = names.dig(listing.symbol, :name) || listing.symbol
    # As a sentence, a heading or a menu calls it: SpaceX.
    def called(listing) = names.dig(listing.symbol, :called) || listing.symbol

    # The young ones that can be chosen, newest first.
    def followed = listings.select(&:young?).sort_by(&:first_day).reverse

    def chosen
      @chosen ||= followed.find { it.symbol == @stock } || followed.find { it.symbol == FEATURED } || followed.first
    end

    def unshown
      return if @stock.blank? || chosen.nil? || chosen.symbol == @stock

      asset = Asset.find_by(symbol: @stock)
      @unshown ||= Unshown.new(name: asset && self.class.label(asset.symbol, asset.processed_name, asset.name_in_text),
                               reason: unshown_reason)
    end

    def menu_name(listing) = self.class.label(listing.symbol, name_of(listing), called(listing))

    # The short name where there is one (SpaceX), else the full one with the ticker.
    def self.label(symbol, name, called) = called == symbol ? "#{name} (#{symbol})" : called

    def standing
      return unless chosen

      @standing ||= Standing.new(listing: chosen,
                                 earlier: listings.select { it.first_day < chosen.first_day && it.age >= chosen.age })
    end

    def horizons
      @horizons ||= HORIZONS.filter_map do |sessions|
        old = listings.select { it.age >= sessions }
        Horizon.new(sessions, old.map { it.at(sessions) - 1 }, old.map { it.index_at(sessions) - 1 }) if old.any?
      end
    end

    def chart
      return unless standing&.earlier&.any?

      @chart ||= Charts::Ages.new(window: window, others: standing.earlier.map(&:line), chosen: chosen.line)
    end

    def window = HORIZONS.find { it >= chosen.age } || AgesService::LONGEST

    def rows
      known, unknown = listings.partition { value_of(it) }
      sorted = known.sort_by { value_of(it) }
      (sort == "name" ? sorted : sorted.reverse) + unknown
    end

    def direct_count = listings.count(&:direct?)
    def returned_count = listings.count(&:returned)

    private

    def unshown_reason
      entry = IpoList::ENTRIES[@stock]
      return :unlisted unless entry

      entry.young? ? :not_ready : :old
    end

    def value_of(listing)
      case sort
      when "first_day" then listing.first_day
      when "name" then I18n.transliterate(name_of(listing)).downcase
      when "offer" then listing.offer
      when "first_close" then listing.first_close
      when "since" then listing.last_growth
      else listing.at(sort.to_i)
      end
    end

    def names
      @names ||= Asset.where(symbol: listings.map(&:symbol)).to_h do |asset|
        [asset.symbol, { name: asset.processed_name, called: asset.name_in_text }]
      end
    end
  end
end
