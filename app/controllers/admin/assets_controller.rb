# frozen_string_literal: true

module Admin
  class AssetsController < Admin::BaseController
    before_action :set_asset, only: %i[edit update destroy]

    def index
      builder = Admin::AssetsIndexBuilder.call(category_filter: params[:category])

      @pagy, @symbols = pagy_array(builder.symbols)
      @categories = builder.categories
      @selected_category = builder.selected_category
    end

    def edit; end

    def update
      if @asset.update(asset_params)
        redirect_to admin_instruments_path, notice: t("flash.admin.asset_updated")
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if Assets::DestroyService.call(@asset)
        redirect_to admin_instruments_path, notice: t("flash.admin.asset_deleted")
      else
        redirect_to admin_instruments_path, alert: t("flash.admin.asset_delete_failed")
      end
    end

    def sync
      category = params[:category].presence
      only_synced = params[:only_synced] == "true"
      DailyAssetUpdateJob.perform_later(I18n.locale.to_s, category, only_synced)

      toast_key = only_synced ? "flash.admin.bulk_update_synced_started" : "flash.admin.bulk_sync_started"
      toast_key += "_category" if category
      toast_message = category ? t(toast_key, category: t("categories.#{category}")) : t(toast_key)
      button_target = only_synced ? "bulk_update_synced_button" : "bulk_sync_button"

      respond_with_sync(button_target, toast_message, category, only_synced)
    end

    def sync_single
      symbol = params[:symbol]
      name = params[:name]
      category = params[:category]

      unless symbol && name && category
        respond_to do |format|
          format.turbo_stream { head :bad_request }
          format.json do
            render json: { status: "error", message: t("flash.admin.missing_params") }, status: :bad_request
          end
        end
        return
      end

      SingleAssetImportJob.perform_later(symbol, name, category, I18n.locale.to_s)

      symbol_data = { symbol: symbol, name: name, category: category, synced: false, loading: true }
      respond_with_sync_single(symbol, symbol_data)
    end

    private

    def set_asset
      @asset = Asset.find_by_symbol!(params[:symbol])
    end

    def asset_params
      # Dynamically determine param key based on asset class
      params.expect(@asset.class.model_name.param_key.to_sym => [:custom_name])
    end

    def respond_with_sync(button_target, toast_message, category, only_synced)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.replace(
              button_target,
              partial: "admin/assets/bulk_sync_button",
              locals: { syncing: true, category: category, only_synced: only_synced }
            ),
            turbo_stream.append(
              "toast_container",
              partial: "shared/toast",
              locals: { message: toast_message, type: "info" }
            )
          ]
        end
        format.json { render json: { status: "queued", message: t("flash.admin.sync_job_queued") } }
      end
    end

    def respond_with_sync_single(symbol, symbol_data)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.replace(
              "asset_row_#{symbol}_actions",
              partial: "admin/assets/asset_actions",
              locals: { symbol_data: symbol_data }
            ),
            turbo_stream.append(
              "toast_container",
              partial: "shared/toast",
              locals: { message: t("flash.admin.syncing_symbol", symbol: symbol), type: "info" }
            )
          ]
        end
        format.json { render json: { status: "queued", message: t("flash.admin.import_job_queued", symbol: symbol) } }
      end
    end
  end
end
