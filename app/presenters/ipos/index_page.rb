# frozen_string_literal: true

module Ipos
  class IndexPage
    # The listing the page opens on, while it is young enough to be set beside the others.
    FEATURED = "SPCX"
    # Sessions: a month, six months, a year, three years and five.
    HORIZONS = [21, 126, 252, 756, AgesService::LONGEST].freeze
    LISTED_HORIZONS = [126, 252, 756].freeze
    SORTS = ["name", "first_day", "offer", "first_close", *LISTED_HORIZONS.map(&:to_s), "since"].freeze

    # Where +listing+ stands beside the +earlier+ ones at its own age.
    Standing = Data.define(:listing, :earlier) do
      delegate :age, :last_date, to: :listing

      def change = listing.last_growth - 1
      def index_change = listing.last_index_growth - 1
      def changes = earlier.map { it.at(age) - 1 }
      def better = changes.count { it > change }
      def middle = Median.of(changes)
    end

    Horizon = Data.define(:sessions, :changes, :index_changes) do
      def count = changes.size
      def higher = EventOutcome.of(changes).rise_share
      def middle = Median.of(changes)
      def ahead = EventOutcome.of(changes.zip(index_changes).map { |change, index| change - index }).rise_share
    end

    def self.build(stock: nil, sort: nil) = new(stock: stock, sort: sort)

    # Where its page shows the stock of +symbol+: beside the others while young enough, else in the list.
    def self.place_of(symbol)
      listing = AgesService.call.find { it.symbol == symbol } if IpoList::ENTRIES.key?(symbol)
      listing && (listing.followed? ? { stock: symbol } : { anchor: "list" })
    end

    def initialize(stock:, sort:)
      @stock = stock
      @sort = SORTS.include?(sort) ? sort : "first_day"
    end

    attr_reader :sort

    def listings = @listings ||= AgesService.call
    def last_date = @last_date ||= listings.map(&:last_date).max

    def stopped_on(listing)
      listing.last_date if listing.last_date < last_date
    end

    def name_of(listing) = names.fetch(listing.symbol, listing.symbol)

    # The young ones that can be chosen, newest first.
    def followed = listings.select(&:followed?).sort_by(&:first_day).reverse

    def chosen
      @chosen ||= followed.find { it.symbol == @stock } || followed.find { it.symbol == FEATURED } || followed.first
    end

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

      @chart ||= Charts::Ages.new(window: window, others: standing.earlier.map(&:growth), middle: middle_line,
                                  chosen: chosen.growth)
    end

    def window = HORIZONS.find { it >= chosen.age } || AgesService::LONGEST

    def rows
      known, unknown = listings.partition { value_of(it) }
      sorted = known.sort_by { value_of(it) }
      (sort == "name" ? sorted : sorted.reverse) + unknown
    end

    def direct_count = listings.count(&:direct?)

    private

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

    # What 1 became for the middle one of the earlier listings old enough, at each session up to the window.
    def middle_line
      (0..window).map { |session| standing.earlier.filter_map { it.at(session) } }
                 .take_while(&:any?).map { Median.of(it) }
    end

    def names = @names ||= Asset.where(symbol: listings.map(&:symbol)).to_h { [it.symbol, it.processed_name] }
  end
end
