# frozen_string_literal: true

class StockUpdateService
  def initialize(stock)
    @stock = stock
  end

  def call
    Rails.logger.info "🔄 Updating stock data for #{@stock.symbol} (#{@stock.name})"

    # Determine if this is a new stock or existing
    if new_stock?
      run_full_import
    else
      run_incremental_import
    end

    Rails.logger.info "✅ Stock update completed for #{@stock.symbol}"
  rescue StandardError => e
    Rails.logger.error "❌ Failed to update stock #{@stock.symbol}: #{e.message}"
    raise e
  end

  private

  def new_stock?
    @stock.stock_values.empty?
  end

  def run_full_import
    Rails.logger.info "📊 Running full import for #{@stock.symbol}"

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
    Rails.logger.info "📊 Running incremental import for #{@stock.symbol}"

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
    output_file = Rails.root.join("#{@stock.symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data.csv")

    # Use virtual environment Python script
    python_path = Rails.root.join("venv/bin/python")
    success = system("#{python_path} stock_data.py #{@stock.symbol} #{output_file}")

    unless success && File.exist?(output_file)
      exit_status = $CHILD_STATUS&.exitstatus
      raise StandardError, "Failed to download data for #{@stock.symbol} (exit code: #{exit_status})"
    end

    output_file
  end

  def download_incremental_data
    output_file = Rails.root.join("#{@stock.symbol.gsub(/[^a-zA-Z0-9]/, '_').downcase}_data_incremental.csv")

    # Use virtual environment Python script (only symbol and output file)
    python_path = Rails.root.join("venv/bin/python")
    success = system("#{python_path} stock_data_incremental.py #{@stock.symbol} #{output_file}")

    unless success && File.exist?(output_file)
      exit_status = $CHILD_STATUS&.exitstatus
      raise StandardError, "Failed to download incremental data for #{@stock.symbol} (exit code: #{exit_status})"
    end

    output_file
  end

  def import_csv_data(file_path)
    Rails.logger.info "📊 Importing data from #{file_path}"

    # Use your existing CSV importer with keyword arguments
    # Category will be preserved from existing stock or auto-detected for new ones
    StockImporters::CsvImporter.call(
      file_path: file_path,
      symbol: @stock.symbol,
      name: @stock.name,
      description: @stock.description,
      category: @stock.category
    )
  end
end
