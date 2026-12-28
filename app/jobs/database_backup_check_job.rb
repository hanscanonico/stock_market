# frozen_string_literal: true

# Says when bin/backup_db stops leaving dumps that restore, or copies of them in the bucket of .env (ADRs 0037 and
# 0043).
class DatabaseBackupCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  # A day plus slack, so that last night's backup still counts while tonight's is being made.
  WINDOW = 26.hours

  def perform
    expect_one("database backup that restores", DatabaseBackup.all)
    expect_one("copy of a backup in the bucket", DatabaseBackup.where.not(copied_at: nil)) if copies_wanted?
  end

  private

  def copies_wanted? = ENV["BACKUP_COPY_URL"].present?

  def expect_one(what, backups)
    return if backups.exists?(created_at: WINDOW.ago..)

    alert("no #{what} in #{WINDOW.inspect}", extra: { newest: backups.maximum(:name) })
  end
end
