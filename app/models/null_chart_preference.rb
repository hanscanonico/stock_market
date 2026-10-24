# frozen_string_literal: true

# Guest stand-in for UserChartPreference: the picker still changes the current page, writes are dropped.
class NullChartPreference
  attr_accessor :enabled_indicators

  def initialize
    @enabled_indicators = []
  end

  def save!; end
end
