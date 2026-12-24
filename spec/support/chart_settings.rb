# frozen_string_literal: true

module ChartSettings
  # They stay folded under the chart of an instrument until one of them is in use.
  def open_chart_settings = find(".chart-settings:not([open]) > summary").click
end

RSpec.configure do |config|
  config.include ChartSettings, type: :system
  config.include ChartSettings, type: :feature
end
