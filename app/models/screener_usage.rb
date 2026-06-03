# frozen_string_literal: true

class ScreenerUsage < ApplicationRecord
  belongs_to :user

  def self.used_today(user)
    where(user:, scan_date: Date.current).count
  end

  def self.recorded?(user, fingerprint)
    exists?(user:, scan_date: Date.current, fingerprint:)
  end

  def self.record!(user, fingerprint)
    find_or_create_by!(user:, scan_date: Date.current, fingerprint:)
  end
end
