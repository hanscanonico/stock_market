# frozen_string_literal: true

# Says when bin/backup_db stops leaving dumps that restore, whatever the reason (docs/adr/0037-restored-backups.md).
class DatabaseBackupCheckJob < ApplicationJob
  include HealthAlerting

  queue_as :maintenance

  # A day plus slack, so that last night's backup still counts while tonight's is being made.
  WINDOW = 26.hours

  def perform
    return if DatabaseBackup.exists?(created_at: WINDOW.ago..)

    alert("no database backup that restores in #{WINDOW.inspect}", extra: { newest: DatabaseBackup.maximum(:name) })
  end
end
