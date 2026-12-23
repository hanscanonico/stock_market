# frozen_string_literal: true

# Declared under `datasets:` in config/indicators.yml.
IndicatorDataset = Data.define(:output, :label, :color, :style, :bars_by, :bar_colors) do
  def self.from_yaml(attrs, abbr:)
    bars_by = attrs["bars_by"]
    if bars_by && !IndicatorDataset::BAR_RULES.key?(bars_by)
      raise ArgumentError, "unknown bars_by #{bars_by.inspect} for #{abbr}"
    end

    new(
      output: attrs.fetch("output", "value").to_sym,
      label: attrs.fetch("label", abbr),
      color: attrs["color"],
      style: (attrs["style"] || {}).transform_keys(&:to_sym),
      bars_by: bars_by,
      bar_colors: attrs["bar_colors"]&.transform_keys(&:to_sym)
    )
  end

  def bars? = !bars_by.nil?
  def compares_bars? = bars_by == "change"

  def bar_colors_for(data)
    IndicatorDataset::BAR_RULES.fetch(bars_by).call(data).map { |up| bar_colors.fetch(up ? :up : :down) }
  end
end

IndicatorDataset::BAR_RULES = {
  "sign" => ->(data) { data.map { |value| value.nil? || value >= 0 } },
  "change" => lambda do |data|
    previous = nil
    data.map do |value|
      up = value.nil? || previous.nil? || value >= previous
      previous = value unless value.nil?
      up
    end
  end
}.freeze
