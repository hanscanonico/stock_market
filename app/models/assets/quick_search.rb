# frozen_string_literal: true

module Assets
  # What a few typed letters most likely mean: the closest names first, then the most traded of today.
  class QuickSearch
    LIMIT = 6
    EXACT, FROM_THE_START, FROM_A_WORD, ANYWHERE = *0..3
    # Brokers write "Airbus SE" and "Accor S.A.", which are Airbus and Accor here.
    BEFORE_LEGAL_FORM = /\A.+(?= (?:s\.?[ae]|n\.?v)\.?\z)/i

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

    def matches
      @matches ||= [@query, @query[BEFORE_LEGAL_FORM]].compact_blank.lazy.map { |text| ranked(text) }.find(&:any?) || {}
    end

    def ranked(text)
      typed = SearchNames.plain(text)
      @among.search(text).in_search_order.group_by { |asset| closeness(asset, typed) }.sort.to_h
    end

    def guesses
      @guesses ||= SearchSuggestionsService.call(query: @query).then { |assets| assets & @among.where(id: assets) }
    end

    # In step with closeness() in tom_select_controller.js, which ranks the assets of a form's list.
    def closeness(asset, typed)
      names = search_names.of(asset)
      return EXACT if names.include?(typed)
      return FROM_THE_START if names.any? { |name| name.start_with?(typed) }

      names.any? { |name| name.include?(" #{typed}") } ? FROM_A_WORD : ANYWHERE
    end

    def search_names = @search_names ||= SearchNames.new
  end
end
