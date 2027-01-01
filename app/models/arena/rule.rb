# frozen_string_literal: true

module Arena
  # One condition of a rulebook. "Price is above SMA(200)" is stored the way alerts compare series, with the price
  # on the right; #displayed reads it back the way it was written.
  class Rule < ScreenerCriteria
    # Last and left out when empty, so strategies saved before keep their config (docs/adr/0068-watched-instruments.md).
    FIELDS = %w[indicator_kind period output comparator threshold compare_kind compare_period compare_output
                watch].freeze

    attribute :watch

    validate :indicators_settle
    validate :threshold_is_finite
    validate :price_meets_an_indicator
    validate :watched_level

    def self.build(fields)
      fields = fields.to_h.stringify_keys.slice(*FIELDS).compact_blank
      fields = fields.except("threshold") if fields["compare_kind"]
      fields["watch"] = SymbolsNames::Successors.current(fields["watch"].to_s) if fields["watch"]
      new(fields["indicator_kind"] == "price" && fields["compare_kind"] ? swap(fields) : fields)
    end

    def self.swap(fields)
      { "indicator_kind" => fields["compare_kind"], "period" => fields["compare_period"],
        "output" => fields["compare_output"], "comparator" => Indicators::Comparator.mirrored(fields["comparator"]),
        "compare_kind" => fields["indicator_kind"], "compare_period" => fields["period"],
        "compare_output" => fields["output"], "watch" => fields["watch"] }.compact
    end

    # Indicators computed over the whole history have no value a replay could agree on.
    def self.configs
      IndicatorConfig::REGISTRY.values.reject(&:full_window?)
    end

    def displayed
      compare_kind == "price" ? self.class.new(self.class.swap(attributes)) : self
    end

    def to_config
      validate # fills in the output of a single-output indicator
      attributes.slice(*FIELDS).merge("threshold" => finite_threshold || threshold_before_type_cast).compact
    end

    # The condition of an alert for the close where this rule starts to hold, or stops.
    def alert_when(starts:)
      side = starts ? comparator : Indicators::Comparator.mirrored(comparator)
      to_config.merge("comparator" => Indicators::Comparator.crossing(side))
    end

    def excludes?(other)
      watch == other.watch && RuleSide.of(to_config).excludes?(RuleSide.of(other.to_config))
    end

    def watched? = watch.present?

    # A price against a plain number, which only means something on one named instrument.
    def price_level? = indicator_kind == "price" && compare_kind.nil?

    def finite_threshold
      number = Float(threshold_before_type_cast, exception: false)
      number if number&.finite?
    end

    private

    def threshold_is_finite
      return if threshold_before_type_cast.nil? || finite_threshold || errors.include?(:threshold)

      errors.add(:threshold, :not_a_number)
    end

    # Prices run from cents to thousands, so one number can't fit a whole list of assets.
    def price_meets_an_indicator
      return unless indicator_kind == "price"
      return %i[indicator_kind output].each { |attribute| errors.delete(attribute) } if watched? && price_level?

      errors.clear
      errors.add(:base, :price_needs_an_indicator)
    end

    # A crossing holds on one close, and the closes of two markets don't come on the same days.
    def watched_level
      return unless watched? && IndicatorAlert::COMPARATORS.include?(comparator) && crosses?

      errors.add(:comparator, :crossing_elsewhere)
    end

    def indicators_settle
      return unless [indicator_kind, compare_kind].any? { |kind| IndicatorConfig::REGISTRY[kind&.to_sym]&.full_window? }

      errors.add(:indicator_kind, :never_settles)
    end
  end
end
