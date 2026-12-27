# frozen_string_literal: true

module IndicatorAlerts
  # The email that the first example alert would have sent at the last close, or nil if none went off.
  module SampleEmail
    def self.build
      result = Indicators::AlertExamplesService.call
      example = Indicators::AlertExample::ALL.find { |alert| result.matches[alert.key].present? }
      asset = example && Asset.find_by_symbol(result.matches[example.key].first.symbol)
      return unless asset

      alert = IndicatorAlert.new(**example.params, asset: asset, last_triggered_bar_on: result.session_date)
      FiredEmail.build(alerts: [alert])
    end
  end
end
