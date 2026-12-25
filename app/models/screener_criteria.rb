# frozen_string_literal: true

class ScreenerCriteria
  include ActiveModel::Model
  include ActiveModel::Attributes
  include ActiveModel::Attributes::Normalization
  include ActiveModel::Validations::Callbacks
  include Indicators::AlertConditionValidations
  include Indicators::AlertCondition

  attribute :indicator_kind
  attribute :period, :integer
  attribute :output
  attribute :comparator
  attribute :threshold, :decimal
  attribute :compare_kind
  attribute :compare_period, :integer
  attribute :compare_output

  validates :comparator, inclusion: { in: IndicatorAlert::COMPARATORS, allow_blank: true }

  # The condition that a match of the last close still meets today, or no longer does.
  def still_met = dup.tap { |criteria| criteria.comparator = Indicators::Comparator.level(comparator) }

  def threshold_before_type_cast = @attributes["threshold"].value_before_type_cast

  def params
    @params ||= {}
  end

  def params=(val)
    @params = val.to_h
  end
end
