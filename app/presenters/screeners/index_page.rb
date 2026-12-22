# frozen_string_literal: true

module Screeners
  class IndexPage
    SORT_OPTIONS = %w[symbol name current_price value].freeze
    PREVIEW_ROWS = 5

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

    # Each ready-made screen, cut to its first rows.
    def ready_screens
      ReadyScreen::ALL.map { |screen| ReadyScreenPage.build(screen: screen, result: ready_result, limit: PREVIEW_ROWS) }
    end

    def submitted?
      @params[:indicator_kind].present?
    end

    def alertable_configs
      IndicatorConfig::REGISTRY.values
    end

    def categories
      Asset::CATEGORIES
    end

    def selected_category
      cat = @params[:category].presence || "all"
      Asset::CATEGORIES.include?(cat) ? cat : "all"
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
      @scan_fingerprint ||= Screeners::Fingerprint.for(condition: criteria, category: selected_category)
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
                                             asset_scope: Screeners::AssetScope.for(selected_category))
      end
    end

    def scan_cache_key
      "screener/scan/#{scan_fingerprint}"
    end

    def sort_matches(raw)
      case sort
      when "value"         then raw.sort_by { |m| m[:value].to_f }
      when "name"          then raw.sort_by { |m| m[:asset].name.to_s }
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
