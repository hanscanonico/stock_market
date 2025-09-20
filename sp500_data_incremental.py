import yfinance as yf
import pandas as pd
from datetime import datetime, timedelta
import os
import sys

def get_latest_date_from_db():
    """
    Get the latest date from the Rails database by running a Rails command
    """
    try:
        # Run Rails command to get the latest stock value date
        cmd = 'rails runner "puts Stock.find_by(symbol: \'^GSPC\')&.latest_stock_value&.date&.strftime(\'%Y-%m-%d\') || \'1970-01-01\'"'
        result = os.popen(cmd).read().strip()
        
        if result:
            return datetime.strptime(result, '%Y-%m-%d')
        else:
            # If no data exists, start from 1970
            return datetime(1970, 1, 1)
    except Exception as e:
        print(f"Error getting latest date from DB: {e}")
        # Fallback to 1970 if there's an error
        return datetime(1970, 1, 1)

def fetch_sp500_data(start_date=None):
    """
    Fetch S&P 500 data from start_date to present
    """
    sp500 = yf.Ticker("^SP500TR")
    
    if start_date:
        # Use start parameter for precise date range
        start_str = start_date.strftime('%Y-%m-%d')
        print(f"Fetching data from {start_str} to present")
        data = sp500.history(start=start_str)
    else:
        period = "max"
        print("Fetching all historical data")
        data = sp500.history(period=period)
    
    return data

def main():
    print("=== S&P 500 Incremental Data Import ===")
    
    # Get the latest date from database
    latest_date = get_latest_date_from_db()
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
    data = fetch_sp500_data(start_date)
    
    if data.empty:
        print("No new data available")
        return
    
    print(f"Fetched {len(data)} new records")
    print("Latest 5 rows:")
    print(data.tail())
    
    # Save to CSV
    data.to_csv("sp500_data_incremental.csv")
    print("Incremental data saved as sp500_data_incremental.csv")
    
    # Show date range
    print(f"Date range: {data.index.min().strftime('%Y-%m-%d')} to {data.index.max().strftime('%Y-%m-%d')}")

if __name__ == "__main__":
    main()
