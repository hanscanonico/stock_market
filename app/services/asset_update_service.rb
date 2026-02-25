# frozen_string_literal: true

class AssetUpdateService
  def self.call(asset)
    new(asset).call
  end

  def initialize(asset)
    @asset = asset
  end

  def call
    Rails.logger.info "🔄 Updating asset data for #{@asset.symbol} (#{@asset.name})"

    # Determine if this is a new asset or existing
    if new_asset?
      run_full_import
    else
      run_incremental_import
    end

    Rails.logger.info "✅ Asset update completed for #{@asset.symbol}"
  rescue StandardError => e
    Rails.logger.error "❌ Failed to update asset #{@asset.symbol}: #{e.message}"
    raise e
  end

  private

  def new_asset?
    (@asset.asset_values_count || 0).zero?
  end

  def run_full_import
    Rails.logger.info "📊 Running full import for #{@asset.symbol}"

    # Download all historical data
    output_file = download_full_data

    begin
      # Import the data
      import_csv_data(output_file)
    ensure
      # Clean up - always runs, even if import fails
      FileUtils.rm_f(output_file.to_s)
    end
  end

  def run_incremental_import
    Rails.logger.info "📊 Running incremental import for #{@asset.symbol}"

    # Download only new data
    output_file = download_incremental_data

    begin
      # Import the data
      import_csv_data(output_file)
    ensure
      # Clean up - always runs, even if import fails
      FileUtils.rm_f(output_file.to_s)
    end
  end

  def download_full_data
    output_file = Rails.root.join("#{@asset.symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data.csv")

    # Use virtual environment Python script
    python_path = Rails.root.join("venv/bin/python")
    script_path = Rails.root.join("asset_data.py").to_s
    success = system(python_path.to_s, script_path, @asset.symbol, output_file.to_s)

    unless success && File.exist?(output_file)
      exit_status = $CHILD_STATUS&.exitstatus
      raise StandardError, "Failed to download data for #{@asset.symbol} (exit code: #{exit_status})"
    end

    output_file
  end

  def download_incremental_data
    output_file = Rails.root.join("#{@asset.symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data_incremental.csv")

    # Use virtual environment Python script (only symbol and output file)
    python_path = Rails.root.join("venv/bin/python")
    script_path = Rails.root.join("asset_data_incremental.py").to_s
    success = system(python_path.to_s, script_path, @asset.symbol, output_file.to_s)

    unless success && File.exist?(output_file)
      exit_status = $CHILD_STATUS&.exitstatus
      raise StandardError, "Failed to download incremental data for #{@asset.symbol} (exit code: #{exit_status})"
    end

    output_file
  end

  def import_csv_data(file_path)
    Rails.logger.info "📊 Importing data from #{file_path}"

    # Use the asset importer with keyword arguments
    # Category will be preserved from existing asset or auto-detected for new ones
    AssetImporters::CsvImporter.call(
      file_path: file_path,
      symbol: @asset.symbol,
      name: @asset.name,
      description: @asset.description,
      category: @asset.category
    )
  end
end
