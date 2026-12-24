# frozen_string_literal: true

module Screeners
  class IndexPage
    SORT_OPTIONS = %w[symbol name current_price value].freeze
    PREVIEW_ROWS = 5
    CRITERIA = [:category, :indicator_kind, :period, :output, :comparator, :threshold,
                :compare_kind, :compare_period, :compare_output, { params: {} }].freeze

    delegate :session_date, to: :ready_result

    def self.build(params:, ability:, user: nil)
      new(params: params, ability: ability, user: user)
    end

    def initialize(params:, ability:, user: nil)
      @params  = params
      @ability = ability
      @user    = user
    end

    def saved_screener
      return if @user.nil? || @params[:saved_screener_id].blank?

      if defined?(@saved_screener)
        @saved_screener
      else
        @saved_screener = @user.saved_screeners.find_by(id: @params[:saved_screener_id])
      end
    end

    def accessible?
      @ability.can?(:use_screener, :asset)
    end

    def ready_screens
      @ready_screens ||= ReadyScreen::ALL.map do |screen|
        ReadyScreenPage.build(screen: screen, result: ready_result, limit: PREVIEW_ROWS)
      end
    end

    # One for all the previews, so the page asks for their prices together.
    def ready_list = @ready_list ||= ReadyScreenPage.price_list(ready_screens.flat_map(&:matches))

    # [[result, its newest price]]
    def priced_results(results, list) = results.zip(list.prices)

    # A list ranked by price keeps the closes it is ranked by.
    def price_list(results) = LiveQuotes::PriceList.new(results.pluck(:asset), live: sort != "current_price")

    def values_now(list) = ValuesNow.build(criteria: criteria, list: list)

    # What a page of matches asks for its refreshes with.
    def live_params = @params.to_h.symbolize_keys.except(:sort, :saved_screener_id).compact_blank

    def submitted?
      @params[:indicator_kind].present?
    end

    def alertable_configs
      IndicatorConfig::REGISTRY.values
    end

    def categories
      AssetScope::CHOICES
    end

    def selected_category
      AssetScope::CHOICES.include?(@params[:category]) ? @params[:category] : "all"
    end

    def empty_watchlist?
      selected_category == AssetScope::WATCHLIST && watchlist_items.none?
    end

    def sort
      SORT_OPTIONS.include?(@params[:sort]) ? @params[:sort] : "symbol"
    end

    def criteria
      @criteria ||= ScreenerCriteria.new(criteria_params)
    end

    def matches
      @matches ||= compute_matches
    end

    def scan_fingerprint
      @scan_fingerprint ||= Fingerprint.for(condition: criteria, category: selected_category, user: @user)
    end

    private

    def ready_result
      @ready_result ||= ReadyScreensService.call
    end

    def compute_matches
      return [] unless submitted? && accessible? && criteria.valid?

      sort_matches(cached_raw_matches)
    end

    def cached_raw_matches
      Rails.cache.fetch(scan_cache_key, expires_in: 5.minutes) do
        Indicators::ScreenerScanService.call(criteria: criteria,
                                             asset_scope: AssetScope.for(selected_category, user: @user))
      end
    end

    def scan_cache_key
      key = "screener/scan/#{scan_fingerprint}"
      return key unless selected_category == AssetScope::WATCHLIST

      "#{key}/#{watchlist_items.cache_key_with_version}"
    end

    def watchlist_items = WatchlistItem.where(user: @user)

    def sort_matches(raw)
      case sort
      when "value"         then raw.sort_by { |m| m[:value].to_f }
      when "name"          then raw.sort_by { |m| m[:asset].name_sort_key }
      when "current_price" then raw.sort_by { |m| m[:asset].current_price.to_f }
      else                      raw.sort_by { |m| m[:asset].symbol.to_s }
      end
    end

    def criteria_params
      {
        indicator_kind: @params[:indicator_kind],
        period: @params[:period],
        params: @params[:params],
        output: @params[:output],
        comparator: @params[:comparator],
        threshold: @params[:threshold],
        compare_kind: @params[:compare_kind],
        compare_period: @params[:compare_period],
        compare_output: @params[:compare_output]
      }
    end
  end
end
