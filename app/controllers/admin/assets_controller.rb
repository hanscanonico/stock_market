# frozen_string_literal: true

module Admin
  class AssetsController < Admin::BaseController
    before_action :set_asset, only: %i[edit update destroy]

    def index
      builder = Admin::AssetsIndexBuilder.new(category_filter: params[:category]).call

      @pagy, @symbols = pagy_array(builder.symbols)
      @categories = builder.categories
      @selected_category = builder.selected_category
    end

    def edit; end

    def update
      if @asset.update(asset_params)
        redirect_to admin_instruments_path, notice: "Asset custom name updated successfully." # rubocop:disable Rails/I18nLocaleTexts
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if Assets::DestroyService.call(@asset)
        redirect_to admin_instruments_path, notice: "Asset deleted successfully." # rubocop:disable Rails/I18nLocaleTexts
      else
        redirect_to admin_instruments_path, alert: "Failed to delete asset." # rubocop:disable Rails/I18nLocaleTexts
      end
    end

    def sync
      DailyAssetUpdateJob.perform_later

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.replace(
              "bulk_sync_button",
              partial: "admin/assets/bulk_sync_button",
              locals: { syncing: true }
            ),
            turbo_stream.append(
              "toast_container",
              partial: "shared/toast",
              locals: { message: "Bulk sync started! Updating all assets...", type: "info" }
            )
          ]
        end
        format.json { render json: { status: "queued", message: "Asset sync job has been queued" } }
      end
    end

    def sync_single
      symbol = params[:symbol]
      name = params[:name]
      category = params[:category]

      unless symbol && name && category
        respond_to do |format|
          format.turbo_stream { head :bad_request }
          format.json { render json: { status: "error", message: "Missing required parameters" }, status: :bad_request }
        end
        return
      end

      SingleAssetImportJob.perform_later(symbol, name, category)

      # Respond with loading state and toast
      symbol_data = { symbol: symbol, name: name, category: category, synced: false, loading: true }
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
              locals: { message: "Syncing #{symbol}...", type: "info" }
            )
          ]
        end
        format.json { render json: { status: "queued", message: "Import job queued for #{symbol}" } }
      end
    end

    private

    def set_asset
      @asset = Asset.find_by_symbol!(params[:symbol])
    end

    def asset_params
      # Dynamically determine param key based on asset class
      params.expect(@asset.class.model_name.param_key.to_sym => [:custom_name])
    end
  end
end
