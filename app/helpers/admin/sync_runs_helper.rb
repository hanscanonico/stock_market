# frozen_string_literal: true

module Admin
  module SyncRunsHelper
    def sync_run_status_badge_class(run)
      return "badge-info" if run.status_running?

      run.failed_count.positive? ? "badge-warning" : "badge-success"
    end

    def sync_attempt_status_badge_class(attempt)
      attempt.status_succeeded? ? "badge-success" : "badge-error"
    end

    def sync_status_label(status) = t("admin.sync_runs.index.status_labels.#{status}")

    def sync_run_scope_label(run)
      category = if run.category.present?
                   category_display_name(run.category)
                 else
                   t("admin.sync_runs.index.all_categories")
                 end
      return category unless run.only_synced?

      "#{category} (#{t('admin.sync_runs.index.only_synced')})"
    end

    def sync_run_source_label(run)
      t("admin.sync_runs.index.source_labels.#{run.source}", default: run.source.to_s.capitalize)
    end
  end
end
