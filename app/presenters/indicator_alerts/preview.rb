# frozen_string_literal: true

module IndicatorAlerts
  # What the alert being filled in amounts to on the asset chosen, or on EXAMPLE until then: where it stands, and how
  # often its condition held.
  class Preview
    EXAMPLE = "^GSPC"
    SERIES = %i[indicator_kind output period compare_kind compare_output compare_period].freeze

    attr_reader :list, :alert, :saved

    delegate :crosses?, to: :condition

    # +saved+ is the alert being changed, as it still is.
    def self.build(alert, saved: nil) = new(alert, saved)

    def initialize(alert, saved)
      @saved = saved
      @condition = ScreenerCriteria.new(alert.attributes.slice(*ScreenerCriteria.attribute_names))
      @saveable = @condition.valid? && threshold_fits?
      @example = alert.asset.nil?
      @alert = IndicatorAlert.new(@condition.attributes.merge(asset: alert.asset || Asset.find_by(symbol: EXAMPLE)))
      @list = LiveQuotes::PriceList.new([@alert.asset].compact, extended_hours: false)
    end

    def example? = @example

    # The address of the form can hold anything.
    def saveable? = @saveable

    # What its refreshes ask for. The example isn't the reader's choice.
    def asked
      alert.condition.merge(asset_id: (alert.asset_id unless example?), alert_id: saved&.id).compact_blank
    end

    def live = list.prices.first

    # A choice is missing, where a complete condition would be counted.
    def incomplete?
      return false unless alert.asset&.recently_priced?

      condition.indicator_kind.blank? || condition.comparator.blank? ||
        [condition.threshold, condition.compare_kind].all?(&:blank?)
    end

    def values = (CurrentValues.build(alerts: [alert]).for(alert) if readable?)

    # Nil unless the price is ahead of the last close.
    def values_now = (ValuesNow.build(alerts: [alert], list: list).for(alert) if readable?)

    def past_year
      return unless checked?

      @past_year ||= PastYearService.call(condition: condition, asset: alert.asset)
    end

    def chart
      return unless priced?

      specs, threshold = readable? ? [alert.indicator_specs, number] : [[], nil]
      chart = ConditionChart.new(asset: alert.asset, specs: specs, threshold: threshold, met_on: past_year&.dates.to_a)
      chart if chart.drawable?
    end

    # Such an alert would go off at once. A crossing of the last close may have been checked already.
    def holds_already?
      return false unless checked? && !example? && (day || !crosses?)

      pair = [alert, alert.asset]
      answer = Indicators::ConditionEvaluationService.answers([pair], newest: { alert.asset_id => day }.compact)[pair]
      answer.holds? && !silent?(answer.bar_date)
    end

    private

    attr_reader :condition

    # A paused alert stays paused, and one that has gone off for this condition waits.
    def silent?(bar_date)
      saved.present? && (!saved.active? || (saved.condition == alert.condition && !saved.due?(bar_date)))
    end

    def threshold_fits? = IndicatorAlert.fits_numeric_column?(:threshold, condition.threshold || 0)

    def number
      condition.threshold if condition.compare_kind.blank? && condition.errors.exclude?(:threshold) && threshold_fits?
    end

    def readable?
      live && condition.indicator_kind.present? && condition.errors.attribute_names.none? { SERIES.include?(it) }
    end

    # Alerts leave out an asset whose prices are old.
    def priced? = live.present? && alert.asset.recently_priced?
    def checked? = @saveable && priced?

    # The one in progress, if the alert can read it.
    def day
      return @day if defined?(@day)

      @day = live.day_in_progress&.then { |bar| bar if alert.readable_from?(bar) }
    end
  end
end
