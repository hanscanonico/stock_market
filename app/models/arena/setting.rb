# frozen_string_literal: true

module Arena
  # A number in a rulebook: an indicator's period, or the level it is compared with in a buy or a sell rule.
  Setting = Data.define(:indicator, :field, :value) do
    # Where each kind of number stands: in the rules of which sides, then under which key for the indicator's own.
    def self.places
      { "period" => [%w[buy sell], { "indicator_kind" => "period", "compare_kind" => "compare_period" }],
        "buy_level" => [%w[buy], { "indicator_kind" => "threshold" }],
        "sell_level" => [%w[sell], { "indicator_kind" => "threshold" }] }
    end

    def self.all_in(config)
      settings = places.flat_map do |field, (sides, numbers)|
        config.values_at(*sides).flatten.compact.product(numbers.to_a).map do |rule, (kind, number)|
          new(indicator: rule[kind], field: field, value: rule[number])
        end
      end
      settings.select(&:movable?).uniq
    end

    def movable?
      value.present? && (field != "period" || IndicatorConfig::REGISTRY.fetch(indicator.to_sym).takes_period?)
    end

    # +step+ is in percent.
    def moved(step) = (value * (100 + step) / 100.0).round

    def move_in(config, step)
      sides, numbers = self.class.places.fetch(field)
      config.merge(sides.index_with { |side| Array(config[side]).map { |rule| move_in_rule(rule, numbers, step) } })
    end

    private

    def move_in_rule(rule, numbers, step)
      own = numbers.filter_map { |kind, number| number if rule[kind] == indicator && rule[number] == value }
      rule.merge(own.index_with { moved(step) })
    end
  end
end
