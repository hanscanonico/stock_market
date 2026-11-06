# frozen_string_literal: true

class DailyAssetUpdateJob < ApplicationJob
  queue_as :imports

  def perform(locale: I18n.default_locale.to_s, category: nil, only_synced: false, source: "schedule",
              full_history: false)
    I18n.with_locale(locale) do
      items = collect_items(category, only_synced)
      run = AssetSyncRun.start!(source: source, category: category, only_synced: only_synced,
                                total_count: items.size)
      Rails.logger.info "🚀 Enqueueing #{items.size} asset update jobs (category: #{category || 'all'}, run: #{run.id})"

      options = full_history ? { run_id: run.id, full_history: true } : { run_id: run.id }
      items.each do |item|
        sym, name, cat = item_fields(item)
        SingleAssetUpdateJob.perform_later(sym, name, cat, locale.to_s, **options)
      end

      Rails.logger.info "✅ Enqueued #{items.size} SingleAssetUpdateJob(s)"
      broadcast_queued(items.size, category, only_synced)
    rescue StandardError => e
      Rails.logger.error "❌ Failed to enqueue daily asset updates: #{e.message}"
      Sentry.capture_exception(e, extra: { category: category, only_synced: only_synced }) if Sentry.initialized?
      broadcast_reset_button(category, only_synced)
      raise
    end
  end

  private

  def collect_items(category, only_synced)
    if only_synced
      scope = Asset.where.not(last_synced_at: nil)
      scope = scope.by_type(category) if category.present?
      scope.to_a
    else
      symbols = Asset.all_defined_symbols
      category.present? ? symbols.select { |s| s[:category] == category } : symbols
    end
  end

  def item_fields(item)
    return [item[:symbol], item[:name], item[:category]] if item.is_a?(Hash)

    [item.symbol, item.name, item.category]
  end

  def broadcast_queued(count, category, only_synced)
    message = if category.present?
                I18n.t("flash.admin.sync_queued_category",
                       category: I18n.t("categories.#{category}"),
                       count: count,
                       default: "Queued #{count} #{category} asset updates")
              else
                I18n.t("flash.admin.sync_queued", count: count, default: "Queued #{count} asset updates")
              end

    Turbo::StreamsChannel.broadcast_append_to(
      "assets",
      target: "toast_container",
      partial: "shared/toast",
      locals: { message: message, type: "info" }
    )

    broadcast_reset_button(category, only_synced)
  end

  def broadcast_reset_button(category, only_synced)
    button_target = only_synced ? "bulk_update_synced_button" : "bulk_sync_button"
    Turbo::StreamsChannel.broadcast_replace_to(
      "assets",
      target: button_target,
      partial: "admin/assets/bulk_sync_button",
      locals: { syncing: false, category: category, only_synced: only_synced }
    )
  end
end
