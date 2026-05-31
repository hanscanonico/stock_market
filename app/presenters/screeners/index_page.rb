# frozen_string_literal: true

module Screeners
  class IndexPage
    SORT_OPTIONS = %w[symbol name current_price value].freeze

    def self.build(params:, ability:)
      new(params: params, ability: ability)
    end

    def initialize(params:, ability:)
      @params  = params
      @ability = ability
    end

    def locked?
      @ability.cannot?(:use_screener, :asset)
    end

    def submitted?
      @params[:indicator_kind].present?
    end

    def alertable_configs
      IndicatorConfig::REGISTRY.values.select { |c| c.alert_metrics.present? }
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

    private

    def compute_matches
      # criteria.valid? must be called here — it populates criteria.errors that views read
      return [] unless submitted? && !locked? && criteria.valid?

      sort_matches(cached_raw_matches)
    end

    def cached_raw_matches
      Rails.cache.fetch(scan_cache_key, expires_in: 5.minutes) do
        Indicators::ScreenerScanService.call(criteria: criteria, asset_scope: build_asset_scope)
      end
    end

    def scan_cache_key
      fingerprint = Digest::SHA256.hexdigest(
        [criteria.indicator_kind, criteria.period, criteria.params,
         criteria.output, criteria.comparator, criteria.threshold,
         criteria.compare_kind, criteria.compare_period, criteria.compare_output,
         selected_category].to_json
      )
      "screener/scan/#{fingerprint}"
    end

    def build_asset_scope
      scope = Asset.where(asset_values_count: 2..)
      scope = scope.by_type(selected_category) unless selected_category == "all"
      scope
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
