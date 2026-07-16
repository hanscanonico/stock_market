# Generic Asset Import System

This system allows you to import any asset data from Yahoo Finance into your Rails database. It supports both full imports and incremental imports (only new data since last import).

## 🚀 Quick Start

### Download Asset Data
```bash
# Download data for any asset
python stock_data.py AAPL                    # Downloads AAPL data
python stock_data.py MSFT msft_data.csv     # Downloads MSFT data to specific file
python stock_data.py ^GSPC sp500_data.csv   # Downloads S&P 500 data
```

### Import Asset Data
```bash
# Generic import (any asset)
CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' INDEX='NASDAQ' rails data:import_asset

# Convenience tasks for common assets
rails data:import_aapl                       # Apple
rails data:import_msft                       # Microsoft
rails data:import_sp500                      # S&P 500
```

### Incremental Import (Recommended)
```bash
# Generic incremental import
SYMBOL=AAPL NAME='Apple Inc.' INDEX='NASDAQ' rails data:import_asset_incremental

# Convenience tasks for common assets
rails data:import_aapl_incremental          # Apple
rails data:import_msft_incremental          # Microsoft
rails data:import_sp500_incremental         # S&P 500
```

## 📋 Available Tasks

### Generic Tasks
- `rails data:import_asset` - Import any asset from CSV
- `rails data:import_asset_incremental` - Incremental import for any asset
- `rails data:import_asset_incremental_verbose` - Verbose incremental import

### Convenience Tasks
- `rails data:import_aapl` - Import Apple Inc.
- `rails data:import_msft` - Import Microsoft Corporation
- `rails data:import_sp500` - Import S&P 500 Index
- `rails data:import_aapl_incremental` - Incremental Apple import
- `rails data:import_msft_incremental` - Incremental Microsoft import
- `rails data:import_sp500_incremental` - Incremental S&P 500 import

## 🔧 Usage Examples

### Import a New Asset (e.g., Tesla)

1. **Download the data:**
```bash
python stock_data.py TSLA
```

2. **Import to database:**
```bash
CSV_FILE=tsla_data.csv SYMBOL=TSLA NAME='Tesla Inc.' INDEX='NASDAQ' rails data:import_asset
```

3. **Set up incremental imports:**
```bash
SYMBOL=TSLA NAME='Tesla Inc.' INDEX='NASDAQ' rails data:import_asset_incremental
```

### Import Multiple Assets

```bash
# Download data for multiple stocks
python stock_data.py AAPL
python stock_data.py MSFT
python stock_data.py GOOGL

# Import all of them
CSV_FILE=aapl_data.csv SYMBOL=AAPL NAME='Apple Inc.' INDEX='NASDAQ' rails data:import_asset
CSV_FILE=msft_data.csv SYMBOL=MSFT NAME='Microsoft Corporation' INDEX='NASDAQ' rails data:import_asset
CSV_FILE=googl_data.csv SYMBOL=GOOGL NAME='Alphabet Inc.' INDEX='NASDAQ' rails data:import_asset
```

### Daily Incremental Imports (Production)

Daily updates are already scheduled — no crontab needed. SolidQueue runs the recurring schedule defined in `config/recurring.yml`: one `DailyAssetUpdateJob` per asset category, staggered overnight (stocks at 02:00, then crypto, indexes, forex, commodities, bonds, ETFs, and interest rates through 05:30).

To update a single asset manually outside that schedule:
```bash
SYMBOL=AAPL rails data:import_asset   # auto-detects incremental mode for existing assets
```

## 📊 Data Structure

### Asset Model
- `symbol` - Asset symbol (e.g., "AAPL", "^GSPC")
- `name` - Full company name (e.g., "Apple Inc.")
- `index` - Market index (e.g., "NASDAQ", "S&P 500")
- `description` - Auto-generated description

### AssetValue Model
- `date` - Trading date
- `open` - Opening price
- `high` - Highest price
- `low` - Lowest price
- `close` - Closing price
- `volume` - Trading volume
- `dividends` - Dividends paid
- `stock_splits` - Stock splits

## 🐍 Python Scripts

### `stock_data.py`
Downloads historical data for any asset symbol.

**Usage:**
```bash
python stock_data.py <SYMBOL> [OUTPUT_FILE]
```

**Examples:**
```bash
python stock_data.py AAPL                    # Downloads to aapl_data.csv
python stock_data.py MSFT msft_data.csv     # Downloads to msft_data.csv
python stock_data.py ^GSPC sp500_data.csv   # Downloads to sp500_data.csv
```

### `stock_data_incremental.py`
Downloads only new data since the last import.

**Usage:**
```bash
python stock_data_incremental.py <SYMBOL> [OUTPUT_FILE]
```

**Features:**
- Automatically detects latest date in database
- Only downloads new data
- Handles timezone-aware dates
- Provides detailed logging

## 🔍 Database Queries

### Find Assets by Index
```ruby
# Find all NASDAQ assets
Stock.by_index('NASDAQ')

# Find all Sall S&P 500 stocksP 500 assets
Stock.by_index('S&P 500')
```

### Get Latest Asset Values
```ruby
# Get latest value for an asset
stock = Stock.find_by(symbol: 'AAPL')
latest_value = asset.latest_asset_value

# Get all assets with their latest values
Stock.includes(:stock_values).map { |s| [s.symbol, s.latest_asset_value&.close] }
```

### Query Asset Data
```ruby
# Get Apple asset values for the last 30 days
aapl = Stock.find_by(symbol: 'AAPL')
recent_values = aapl.asset_values.recent.limit(30)

# Get stock values for a date range
aapl.asset_values.by_date_range(1.month.ago, Date.current)
```

## ⚠️ Important Notes

1. **Symbol Format**: Use Yahoo Finance symbols (e.g., "^GSPC" for S&P 500, "AAPL" for Apple)

2. **Incremental vs Full Import**: 
   - Use incremental imports for regular updates (faster, no duplicates)
   - Use full imports only for initial data or when fixing issues

3. **File Cleanup**: Incremental imports automatically clean up temporary CSV files

4. **Error Handling**: The system provides detailed error messages and preserves files for debugging when errors occur

5. **Virtual Environment**: Make sure to activate the Python virtual environment before running Python scripts

## 🛠️ Adding New Assets

To add support for a new asset:

1. **Download the data:**
```bash
python stock_data.py <SYMBOL>
```

2. **Import to database:**
```bash
CSV_FILE=<symbol>_data.csv SYMBOL=<SYMBOL> NAME='<Company Name>' INDEX='<Market>' rails data:import_asset
```

3. **Test incremental import:**
```bash
SYMBOL=<SYMBOL> NAME='<Company Name>' INDEX='<Market>' rails data:import_asset_incremental
```

4. **Optional: Add convenience task** by editing the rake files to include your asset.

## 📈 Performance

- **Incremental imports**: Only fetch new data (typically 1-30 records)
- **Full imports**: Fetch all historical data (can be 10,000+ records)
- **Database constraints**: Prevent duplicate records automatically
- **Progress indicators**: Show import progress for large datasets

This system is designed to be efficient, reliable, and easy to use for importing any asset data from Yahoo Finance.
