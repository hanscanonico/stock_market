# frozen_string_literal: true

module Assets
  # What a few typed letters most likely mean: the closest names first, then the most traded of today.
  class QuickSearch
    LIMIT = 6
    EXACT, FROM_THE_START, FROM_A_WORD, ANYWHERE = *0..3

    attr_reader :query

    def initialize(query, among: Asset.all)
      @query = query.to_s.squish
      @among = among
    end

    def assets = all.first(LIMIT).presence || guesses

    def all = @all ||= matches.values.flatten

    def guessed? = matches.empty? && guesses.any?

    def count = all.size

    def more? = count > LIMIT

    # The asset to open without asking which one, if the search leaves no doubt.
    def answer
      closeness, closest = matches.first
      closest.first if closest && (closeness == EXACT || closest.one?)
    end

    private

    def matches = @matches ||= @query.empty? ? {} : found.group_by { |asset| closeness(asset) }.sort.to_h
    def found = @among.search(@query).most_traded_first.order(:symbol)

    def guesses = @guesses ||= SearchSuggestionsService.call(query: @query)

    def closeness(asset)
      names = names_of(asset)
      return EXACT if names.include?(typed)
      return FROM_THE_START if names.any? { |name| name.start_with?(typed) }

      names.any? { |name| name.include?(" #{typed}") } ? FROM_A_WORD : ANYWHERE
    end

    def names_of(asset)
      [asset.symbol, asset.processed_name, asset.name, *nicknames[asset.symbol]&.split(", ")].map { |name| plain(name) }
    end

    def typed = @typed ||= plain(@query)

    def nicknames = @nicknames ||= Asset.nicknames

    # "^GSPC" is typed gspc, and "BRK-B" brk.b.
    def plain(name) = Asset.fold_name(name).tr("-", ".").delete_prefix("^")
  end
end
