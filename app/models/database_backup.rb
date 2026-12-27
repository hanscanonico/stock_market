# frozen_string_literal: true

# A dump that bin/backup_db wrote and could restore. The script writes the row itself.
class DatabaseBackup < ApplicationRecord
  validates :name, presence: true
end
