# frozen_string_literal: true

module Arena
  # A number in a strategy's rules: an indicator's period, the level it is compared with in a buy or a sell rule, or,
  # without an indicator, an exit limit in percent or a rotation's number of months or of assets held.
  Setting = Data.define(:indicator, :field, :value) do
    # Where each kind of number stands: in the rules of which sides, then under which key for the indicator's own.
    def self.places
      { "period" => [%w[buy sell], { "indicator_kind" => "period", "compare_kind" => "compare_period" }],
        "buy_level" => [%w[buy], { "indicator_kind" => "threshold" }],
        "sell_level" => [%w[sell], { "indicator_kind" => "threshold" }] }
    end

    def self.all_in(config)
      in_rules = places.flat_map do |field, (sides, numbers)|
        config.values_at(*sides).flatten.compact.product(numbers.to_a).map do |rule, (kind, number)|
          new(indicator: rule[kind], field: field, value: plain(rule[number]))
        end
      end
      alone = [*Rulebook::LIMITS.keys.map(&:to_s), *(Rotation::NUMBERS if config.key?("months"))].map do |key|
        new(indicator: nil, field: key, value: plain(config[key]))
      end
      (in_rules + alone).select(&:movable?).uniq
    end

    # Each number with each step it is tested at.
    def self.versions_in(config)
      all_in(config).flat_map { |setting| setting.steps_in(config).map { |step| [setting, step] } }
    end

    # 30 and not 30.0.
    def self.plain(number)
      number.is_a?(Float) && number == number.to_i ? number.to_i : number
    end

    def limit? = Rulebook::LIMITS.key?(field.to_sym)
    def of_rotation? = Rotation::NUMBERS.include?(field)

    # A price has no scale to move a level along: it is set against a number only in a rule that reads another
    # instrument, in that instrument's unit.
    def movable?
      value.present? && value.nonzero? && indicator != "price" && (field != "period" || indicator_config.takes_period?)
    end

    # An RSI is never above 100: a level moved past the end of the scale would never be reached.
    def steps_in(config)
      scale = scale_in(config)
      SettingResult::STEPS.select { |step| scale.cover?(moved(step)) }
    end

    # +step+ is in percent. A short period moves by at least one day for 10% and two for 20%, and the small numbers of a
    # rotation by exactly one and two.
    def moved(step)
      return value + (step / 10) if of_rotation?

      change = value * step / 100.0
      return value + ((step <=> 0) * change.abs.round.clamp((step.abs / 10)..)) if field == "period"

      number = value + change
      digits = number.abs >= 10 ? 0 : 2 - Math.log10(number.abs).floor # whole, or three significant digits
      self.class.plain(number.round(digits))
    end

    def move_in(config, step)
      return config.merge(field => moved(step)) if limit? || of_rotation?

      sides, numbers = self.class.places.fetch(field)
      config.merge(sides.index_with { |side| Array(config[side]).map { |rule| move_in_rule(rule, numbers, step) } })
    end

    private

    def indicator_config = IndicatorConfig::REGISTRY.fetch(indicator.to_sym)

    def scale_in(config)
      return Rulebook::LIMITS.fetch(field.to_sym) if limit?
      return Rotation.build(config).scales.fetch(field) if of_rotation?
      return indicator_config.workable_periods if field == "period"

      indicator_config.pane.values_at("yMin", "yMax").then { |low, high| low..high }
    end

    def move_in_rule(rule, numbers, step)
      own = numbers.filter_map { |kind, number| number if rule[kind] == indicator && rule[number] == value }
      rule.merge(own.index_with { moved(step) })
    end
  end
end
