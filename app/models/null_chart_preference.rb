# frozen_string_literal: true

# Stands in for a UserChartPreference when a guest adds or removes an indicator.
# The picker still mutates the chart for the current page, but there is no user
# to persist the choice to, so writes are dropped rather than saved.
class NullChartPreference
  attr_accessor :enabled_indicators

  def initialize
    @enabled_indicators = []
  end

  def save!; end
end
