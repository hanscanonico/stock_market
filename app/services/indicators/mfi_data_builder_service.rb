# frozen_string_literal: true

module Indicators
  class MfiDataBuilderService < PeriodBuilderBaseService
    private

    def calculator_class = MfiCalculatorService
    def kind             = :mfi
    def label_prefix     = "MFI"
    def pane             = "mfi"
  end
end
