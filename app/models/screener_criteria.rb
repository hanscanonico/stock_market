# frozen_string_literal: true

class ScreenerCriteria
  include ActiveModel::Model
  include ActiveModel::Attributes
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

  validates :indicator_kind, presence: true
  validates :output, presence: true
  validates :comparator, presence: true, inclusion: { in: IndicatorAlert::COMPARATORS, allow_blank: true }

  def threshold_before_type_cast = @attributes["threshold"].value_before_type_cast

  def params
    @params ||= {}
  end

  def params=(val)
    @params = val.to_h
  end
end
