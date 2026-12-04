# frozen_string_literal: true

# One chart dataset an indicator draws, declared under `datasets:` in config/indicators.yml.
IndicatorDataset = Data.define(:output, :label, :color, :style, :bars, :bar_colors) do
  def self.from_yaml(attrs, abbr:)
    new(
      output: attrs.fetch("output", "value").to_sym,
      label: attrs.fetch("label", abbr),
      color: attrs["color"],
      style: (attrs["style"] || {}).transform_keys(&:to_sym),
      bars: attrs["bars"],
      bar_colors: attrs["bar_colors"]&.transform_keys(&:to_sym)
    )
  end

  def bars? = !bars.nil?
end
