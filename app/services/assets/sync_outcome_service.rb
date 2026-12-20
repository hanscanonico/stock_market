# frozen_string_literal: true

module Assets
  # Ends every sync (scheduled, admin or rake) once: given the synced asset, or the error of its final attempt.
  # Each step is best-effort, so telemetry never fails the sync or triggers a re-import (ADR 0002).
  class SyncOutcomeService
    include Callable

    def initialize(symbol:, name:, category:, asset: nil, error: nil, attempt_number: 1, run_id: nil,
                   announce: false, price_source: Assets::SyncService.price_source)
      @symbol = symbol
      @name = name
      @category = category
      @asset = asset
      @error = error
      @attempt_number = attempt_number
      @run_id = run_id
      @announce = announce
      @price_source = price_source
    end

    def call
      @error ? record_failure : record_success
    end

    private

    def record_success
      data_through = best_effort { @asset.asset_values.maximum(:date) }
      record_attempt(asset: @asset, status: "succeeded", data_through: data_through)
      best_effort { OutboxEvent.record_asset_data_updated!(@asset) }
      best_effort do
        broadcast_row(@asset)
        broadcast_toast(I18n.t("flash.admin.import_success", symbol: @symbol), "success") if @announce
      end
    end

    def record_failure
      report_to_sentry
      existing = best_effort { Asset.find_by_symbol(@symbol) }
      record_attempt(asset: existing, status: "failed", error_class: @error.class.name,
                     error_message: @error.message.to_s.truncate(1000))
      best_effort do
        broadcast_row(existing)
        broadcast_toast(I18n.t("flash.admin.import_failed", symbol: @symbol, error: @error.message), "error")
      end
    end

    def record_attempt(**attributes)
      best_effort do
        AssetSyncAttempt.create!(asset_sync_run_id: @run_id, symbol: @symbol, category: @category,
                                 attempt_number: @attempt_number, price_source: @price_source.name_for(@symbol),
                                 **attributes)
        AssetSyncRun.find(@run_id).record_outcome!(succeeded: attributes[:status] == "succeeded") if @run_id
      end
    end

    # A missing symbol is a data problem rather than a bug (ADR 0001).
    def report_to_sentry
      return if @error.is_a?(PriceSources::NoDataError) || !Sentry.initialized?

      Sentry.capture_exception(@error, extra: { symbol: @symbol, category: @category, attempt: @attempt_number })
    end

    def best_effort
      yield
    rescue StandardError => e
      Rails.logger.error("Sync outcome step failed for #{@symbol}: #{e.message}")
      Sentry.capture_exception(e, extra: { symbol: @symbol }) if Sentry.initialized?
    end

    def broadcast_row(asset)
      symbol_data = Admin::AssetRow.symbol_data(symbol: @symbol, name: @name, category: @category, asset: asset)
      Turbo::StreamsChannel.broadcast_replace_to("assets", target: "asset_row_#{@symbol}",
                                                           partial: "admin/assets/asset_row",
                                                           locals: { symbol_data: symbol_data })
    end

    def broadcast_toast(message, type)
      Turbo::StreamsChannel.broadcast_append_to("assets", target: "toast_container", partial: "shared/toast",
                                                          locals: { message: message, type: type })
    end
  end
end
