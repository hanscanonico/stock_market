# frozen_string_literal: true

module Indicators
  class KlingerDataBuilderService
    include Callable
    include ChartDatasetHelper

    # Keep in sync with --color-klinger and --color-klinger-signal tokens in 00-design-tokens.css
    KO_COLOR     = "rgb(59, 130, 246)"
    SIGNAL_COLOR = "rgb(234, 88, 12)"

    def initialize(asset_values:, warmup_values: [])
      @asset_values  = asset_values
      @warmup_values = warmup_values
    end

    def call
      result = KlingerCalculatorService.call(asset_values: @asset_values, warmup_values: @warmup_values)

      [
        build_dataset(label: "KO (34,55)", data: result[:ko], border_color: KO_COLOR)
          .merge(borderWidth: 1.5, pointRadius: 0, pane: "klinger"),
        build_dataset(label: "Signal (13)", data: result[:signal], border_color: SIGNAL_COLOR)
          .merge(borderWidth: 1.5, pointRadius: 0, borderDash: [4, 4], pane: "klinger")
      ]
    end
  end
end
