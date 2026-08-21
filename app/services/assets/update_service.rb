# frozen_string_literal: true

module Assets
  class UpdateService
    include Callable

    FULL_IMPORT_TIMEOUT = 300  # 5 minutes for full historical download
    INCREMENTAL_TIMEOUT = 120  # 2 minutes for incremental download

    def initialize(asset)
      @asset = asset
    end

    def call
      Rails.logger.info "🔄 Updating asset data for #{@asset.symbol} (#{@asset.name})"

      if new_asset?
        run_full_import
      else
        run_incremental_import
      end

      Rails.logger.info "✅ Asset update completed for #{@asset.symbol}"
    rescue StandardError => e
      # Deliberately broad: this is the sync boundary and the caller decides
      # whether to retry. The owning job reports to Sentry once retries are
      # exhausted, so log and re-raise without escalating an attempt that may
      # still succeed.
      Rails.logger.error "❌ Failed to update asset #{@asset.symbol}: #{e.message}"
      raise e
    end

    private

    def new_asset?
      (@asset.asset_values_count || 0).zero?
    end

    def run_full_import
      Rails.logger.info "📊 Running full import for #{@asset.symbol}"
      output_file = download_full_data
      begin
        import_csv_data(output_file)
      ensure
        FileUtils.rm_f(output_file.to_s)
      end
    end

    def run_incremental_import
      Rails.logger.info "📊 Running incremental import for #{@asset.symbol}"
      output_file = download_incremental_data
      return Rails.logger.info "✅ #{@asset.symbol} is already up to date" unless output_file

      begin
        import_csv_data(output_file)
      ensure
        FileUtils.rm_f(output_file.to_s)
      end
    end

    def download_full_data
      output_file = build_output_path("data")
      script_path = Rails.root.join("asset_data.py").to_s

      PythonScriptRunnerService.call(
        timeout: FULL_IMPORT_TIMEOUT,
        command: [python_path, script_path, @asset.symbol, output_file.to_s]
      )

      unless File.exist?(output_file)
        raise PythonScriptRunnerService::Error,
              "Failed to download full data for #{@asset.symbol}"
      end

      output_file
    end

    def download_incremental_data
      output_file = build_output_path("data_incremental")
      script_path = Rails.root.join("asset_data_incremental.py").to_s

      # Pass the latest date from Ruby — avoids a costly `rails runner` call inside Python
      latest_date = @asset.asset_values.maximum(:date)&.strftime("%Y-%m-%d") || "1970-01-01"

      PythonScriptRunnerService.call(
        timeout: INCREMENTAL_TIMEOUT,
        command: [python_path, script_path, @asset.symbol, output_file.to_s, latest_date]
      )

      # Python exits 0 with no file when data is already up to date
      return nil unless File.exist?(output_file)

      output_file
    end

    def python_path
      Rails.root.join("venv/bin/python").to_s
    end

    def build_output_path(suffix)
      safe_symbol = @asset.symbol.gsub(/[^a-zA-Z0-9]/, "_").downcase
      Rails.root.join("tmp/#{safe_symbol}_#{suffix}.csv")
    end

    def import_csv_data(file_path)
      Rails.logger.info "📊 Importing data from #{file_path}"
      AssetImporters::CsvImporterService.call(
        file_path: file_path,
        symbol: @asset.symbol,
        name: @asset.name,
        description: @asset.description,
        category: @asset.category
      )
    end
  end
end
