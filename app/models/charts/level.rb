# frozen_string_literal: true

module Charts
  # A line across a chart, with its value beside it.
  Level = Data.define(:value, :height, :marked) do
    def initialize(value:, height:, marked: value.zero?) = super
  end
end
