# frozen_string_literal: true

class SavedScreener < ApplicationRecord
  include Indicators::AlertConditionValidations
  include Indicators::AlertCondition

  FREE_LIMIT = 1
  PRO_LIMIT = 10
  RENOTIFY_COOLDOWN = 7.days

  belongs_to :user
  has_many :matches, class_name: "SavedScreenerMatch", dependent: :delete_all

  enum :comparator, IndicatorAlert::COMPARATORS.index_with { |c| c }, prefix: false

  scope :active, -> { where(active: true) }
  scope :notifying, -> { active.where(notify: true) }

  before_validation :clamp_notify_for_free_plan

  validates :name, presence: true, length: { maximum: 80 }
  validates :category, inclusion: { in: Asset::CATEGORIES + ["all"] }
  validates :indicator_kind, presence: true
  validates :output, presence: true
  validates :comparator, presence: true, inclusion: { in: IndicatorAlert::COMPARATORS }
  validate :below_saved_screener_quota, on: :create

  def scan_fingerprint
    Screeners::Fingerprint.for(condition: self, category: category)
  end

  def quota_limit
    user&.pro? ? PRO_LIMIT : FREE_LIMIT
  end

  private

  # The nightly email is Pro-only; a free user's save must still succeed, so
  # the flag is clamped instead of rejected. Downgraded Pro users keep
  # notify: true rows — the nightly job re-checks the plan at send time.
  def clamp_notify_for_free_plan
    self.notify = false if notify? && user && !user.pro?
  end

  def below_saved_screener_quota
    return if user.nil?
    return if user.saved_screeners.count < quota_limit

    errors.add(:base, :saved_screener_quota_exceeded, limit: quota_limit)
  end
end
