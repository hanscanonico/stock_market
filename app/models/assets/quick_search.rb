# frozen_string_literal: true

module Assets
  # What a few typed letters most likely mean: the closest names first, then the most traded of today.
  class QuickSearch
    LIMIT = 6
    EXACT, FROM_THE_START, FROM_A_WORD, ANYWHERE = *0..3
    LAST_BARS = <<~SQL.squish
      LEFT JOIN asset_values AS last_bars
      ON last_bars.asset_id = assets.id AND last_bars.date = assets.current_price_date
    SQL
    # An index counts the shares of its members, a crypto counts dollars, and a futures contract is for many units.
    MONEY_TRADED = <<~SQL.squish
      last_bars.volume * CASE assets.assetable_type
        WHEN 'Assets::Index' THEN 1 WHEN 'Assets::Crypto' THEN 1 WHEN 'Assets::Commodity' THEN last_bars.close * 1000
        ELSE last_bars.close END
    SQL

    attr_reader :query

    def initialize(query)
      @query = query.to_s.squish
    end

    def assets = matches.values.flatten.first(LIMIT).presence || guesses

    def guessed? = matches.empty? && guesses.any?

    def count = matches.values.sum(&:size)

    def more? = count > LIMIT

    # The asset to open without asking which one, if the search leaves no doubt.
    def answer
      closeness, closest = matches.first
      closest.first if closest && (closeness == EXACT || closest.one?)
    end

    private

    def matches = @matches ||= @query.empty? ? {} : found.group_by { |asset| closeness(asset) }.sort.to_h

    def found
      still_traded = Asset.arel_table[:current_price_date].gteq(Asset.stale_cutoff)
      Asset.search(@query).joins(LAST_BARS)
           .reorder(still_traded.desc.nulls_last, Arel.sql("#{MONEY_TRADED} DESC NULLS LAST"), :symbol)
    end

    def guesses = @guesses ||= SearchSuggestionsService.call(query: @query)

    def closeness(asset)
      names = [asset.symbol, asset.processed_name, *nicknames[asset.symbol]&.split(", ")].map { |name| plain(name) }
      return EXACT if names.include?(typed)
      return FROM_THE_START if names.any? { |name| name.start_with?(typed) }

      names.any? { |name| name.include?(" #{typed}") } ? FROM_A_WORD : ANYWHERE
    end

    def typed = @typed ||= plain(@query)

    def nicknames = @nicknames ||= Asset.nicknames

    # "^GSPC" is typed gspc, and "BRK-B" brk.b.
    def plain(name) = Asset.fold_name(name).tr("-", ".").delete_prefix("^")
  end
end
