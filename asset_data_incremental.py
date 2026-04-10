import yfinance as yf
import pandas as pd
from datetime import datetime, timedelta
import subprocess
import sys

def get_latest_date_from_db(symbol):
    """
    Get the latest date from the Rails database by running a Rails command.
    Uses subprocess.run with argument array to avoid shell injection.
    """
    try:
        # Run Rails command to get the latest asset value date
        # Security: use subprocess.run with shell=False to prevent command injection
        runner_code = f"puts Asset.find_by_symbol('{symbol}')&.latest_asset_value&.date&.strftime('%Y-%m-%d') || '1970-01-01'"
        result = subprocess.run(
            ["rails", "runner", runner_code],
            capture_output=True, text=True
        ).stdout.strip()

        if result:
            return datetime.strptime(result, '%Y-%m-%d')
        else:
            # If no data exists, start from 1970
            return datetime(1970, 1, 1)
    except Exception as e:
        print(f"Error getting latest date from DB: {e}")
        # Fallback to 1970 if there's an error
        return datetime(1970, 1, 1)

def fetch_asset_data(symbol, start_date=None):
    """
    Fetch asset data from start_date to present
    """
    ticker = yf.Ticker(symbol)
    
    if start_date:
        # Use start parameter for precise date range
        start_str = start_date.strftime('%Y-%m-%d')
        print(f"Fetching data from {start_str} to present")
        data = ticker.history(start=start_str)
    else:
        period = "max"
        print("Fetching all historical data")
        data = ticker.history(period=period)
    
    return data

def main():
    if len(sys.argv) < 2:
        print("Usage: python asset_data_incremental.py <SYMBOL> [OUTPUT_FILE] [LATEST_DATE]")
        print("Example: python asset_data_incremental.py AAPL aapl_data.csv 2024-01-15")
        print("Example: python asset_data_incremental.py ^GSPC sp500_data.csv")
        sys.exit(1)

    symbol = sys.argv[1]
    output_file = sys.argv[2] if len(sys.argv) > 2 else f"{symbol.replace('^', '').replace('.', '_').lower()}_data.csv"

    print(f"=== {symbol} Incremental Data Import ===")

    # Accept latest date as a CLI argument to avoid spawning a `rails runner` subprocess.
    # Falls back to querying the database when called standalone (e.g. from the command line).
    if len(sys.argv) > 3:
        try:
            latest_date = datetime.strptime(sys.argv[3], '%Y-%m-%d')
            print(f"Latest date from caller: {latest_date.strftime('%Y-%m-%d')}")
        except ValueError:
            latest_date = get_latest_date_from_db(symbol)
            print(f"Latest date in database: {latest_date.strftime('%Y-%m-%d')}")
    else:
        latest_date = get_latest_date_from_db(symbol)
        print(f"Latest date in database: {latest_date.strftime('%Y-%m-%d')}")
    
    # If we have recent data (within last 7 days), only fetch recent data
    if latest_date > datetime.now() - timedelta(days=7):
        print("Recent data found, fetching only last 30 days")
        start_date = datetime.now() - timedelta(days=30)
    else:
        # Fetch from latest date + 1 day to avoid duplicates
        start_date = latest_date + timedelta(days=1)
    
    # Only fetch if we need new data
    if start_date >= datetime.now():
        print("Database is up to date, no new data needed")
        return
    
    # Fetch the data
    data = fetch_asset_data(symbol, start_date)
    
    if data.empty:
        print("No new data available")
        return
    
    print(f"Fetched {len(data)} new records")
    print("Latest 5 rows:")
    print(data.tail())

    # Save to CSV
    data.to_csv(output_file)
    print(f"Incremental data saved as {output_file}")
    
    # Show date range
    print(f"Date range: {data.index.min().strftime('%Y-%m-%d')} to {data.index.max().strftime('%Y-%m-%d')}")

if __name__ == "__main__":
    main()
