# frozen_string_literal: true

class SavedScreener < ApplicationRecord
  include Indicators::AlertConditionValidations
  include Indicators::AlertCondition

  RENOTIFY_COOLDOWN = 7.days

  belongs_to :user
  has_many :matches, class_name: "SavedScreenerMatch", dependent: :delete_all

  enum :comparator, IndicatorAlert::COMPARATORS.index_with { |c| c }, prefix: false, validate: { allow_nil: true }

  scope :active, -> { where(active: true) }
  scope :notifying, -> { active.where(notify: true) }

  before_validation :clamp_notify_to_plan, if: -> { new_record? || notify_changed? }

  validates :name, presence: true, length: { maximum: 80 }
  validates :category, inclusion: { in: Screeners::AssetScope::CHOICES }
  validates :indicator_kind, presence: true
  validates :output, presence: true
  validates :comparator, presence: true
  validate :below_saved_screener_quota, on: :create

  def scan_fingerprint
    Screeners::Fingerprint.for(condition: self, category: category, user: user)
  end

  def asset_scope
    Screeners::AssetScope.for(category, user: user)
  end

  private

  # Clamped, not rejected, so a free user's save still succeeds. Downgraded users keep notify: true;
  # the nightly job re-checks the plan at send time.
  def clamp_notify_to_plan
    self.notify = false if notify? && user && !Entitlement.notify_saved_screener?(user)
  end

  def below_saved_screener_quota
    return if user.nil? || Entitlement.saved_screener_quota_left?(user)

    errors.add(:base, :saved_screener_quota_exceeded, limit: Entitlement.saved_screener_limit(user))
  end
end
