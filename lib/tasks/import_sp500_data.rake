namespace :data do
  desc "Import S&P 500 data from CSV file"
  task import_sp500: :environment do
    require "csv"

    puts "Starting S&P 500 data import..."

    # Create or find the S&P 500 stock record
    stock = Stock.find_or_create_by(symbol: "^GSPC") do |s|
      s.name = "S&P 500"
      s.index = "S&P 500"
      s.description = "S&P 500 Index - Market capitalization-weighted index of 500 large-cap stocks"
    end

    puts "Stock record: #{stock.name} (#{stock.symbol})"

    # Read and parse the CSV file
    csv_file = Rails.root.join("sp500_data.csv")

    unless File.exist?(csv_file)
      puts "Error: sp500_data.csv not found in Rails root directory"
      exit 1
    end

    # Count existing records
    existing_count = stock.stock_values.count
    puts "Existing records: #{existing_count}"

    # Import data
    imported_count = 0
    skipped_count = 0

    CSV.foreach(csv_file, headers: true) do |row|
      begin
        # Parse the date
        date = Date.parse(row["Date"])

        # Check if record already exists
        existing_record = stock.stock_values.find_by(date: date)
        if existing_record
          skipped_count += 1
          next
        end

        # Create new stock value record
        stock_value = stock.stock_values.create!(
          date: date,
          open: row["Open"].to_f,
          high: row["High"].to_f,
          low: row["Low"].to_f,
          close: row["Close"].to_f,
          volume: row["Volume"].to_i,
          dividends: row["Dividends"].to_f,
          stock_splits: row["Stock Splits"].to_f
        )

        imported_count += 1

        # Progress indicator
        if imported_count % 1000 == 0
          puts "Imported #{imported_count} records..."
        end

      rescue => e
        puts "Error processing row: #{row.inspect}"
        puts "Error: #{e.message}"
        next
      end
    end

    puts "Import completed!"
    puts "Records imported: #{imported_count}"
    puts "Records skipped (already existed): #{skipped_count}"
    puts "Total records in database: #{stock.stock_values.count}"
  end
end
