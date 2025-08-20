# frozen_string_literal: true

namespace :data do
  desc "Import S&P 500 data from CSV file"
  task import_sp500: :environment do
    importer = StockImporters::Sp500Importer.new
    importer.import
  end

  desc "Import stock data from CSV file"
  task :import_stock, %i[csv_file symbol name index] => :environment do |_task, args|
    unless args[:csv_file] && args[:symbol] && args[:name]
      puts "Usage: rails data:import_stock[filename.csv,symbol,name,index]"
      puts "Example: rails data:import_stock[sp500_data.csv,^GSPC,S&P 500,S&P 500]"
      puts "Example: rails data:import_stock[aapl_data.csv,AAPL,Apple Inc.,NASDAQ]"
      exit 1
    end

    file_path = Rails.root.join(args[:csv_file])
    importer = StockImporters::CsvImporter.new(
      file_path: file_path,
      symbol: args[:symbol],
      name: args[:name],
      index: args[:index]
    )

    importer.import
  end
end
