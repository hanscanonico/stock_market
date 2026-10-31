import argparse
import sys

import yfinance as yf
from yfinance.exceptions import YFPricesMissingError, YFTzMissingError

NO_DATA_EXIT_CODE = 3  # keep in sync with PriceSources::PythonScriptRunnerService
FAILURE_EXIT_CODE = 1
CONTROL_SYMBOL = "^GSPC"
YAHOO_NO_DATA_REASON = "No data found"
UNEXPLAINED_PRICES_TEXT = "no price data found"
YAHOO_EXPLAINED_TEXT = "Yahoo "


def yahoo_is_healthy():
    try:
        if yf.Ticker(CONTROL_SYMBOL).history(period="5d", raise_errors=True).empty:
            raise ValueError("empty response")
        return True
    except Exception as e:
        print(f"{CONTROL_SYMBOL} failed too: {e}", file=sys.stderr)
        return False


def is_unexplained(error):
    if isinstance(error, YFTzMissingError):
        return True
    message = str(error)
    return (
        isinstance(error, YFPricesMissingError)
        and UNEXPLAINED_PRICES_TEXT in message
        and YAHOO_EXPLAINED_TEXT not in message
    )


# The classification table and its evidence are in docs/adr/0001-market-data-freshness.md.
def no_data_is_proven(error):
    if isinstance(error, YFPricesMissingError) and YAHOO_NO_DATA_REASON in str(error):
        return True
    return is_unexplained(error) and yahoo_is_healthy()


def fetch_history(symbol, since):
    ticker = yf.Ticker(symbol)
    # Without raise_errors yfinance also returns an empty frame for an outage, which isn't "no data".
    if since:
        return ticker.history(start=since, raise_errors=True)
    return ticker.history(period="max", raise_errors=True)


def download_asset_data(symbol, output_file, since=None):
    """
    Returns the process exit code
    """
    try:
        data = fetch_history(symbol, since)

        if data.empty:
            print(f"Error downloading data for {symbol}: empty response", file=sys.stderr)
            return FAILURE_EXIT_CODE

        data.to_csv(output_file)
        print(f"Saved {len(data)} rows for {symbol} to {output_file}")
        return 0

    except Exception as e:
        if no_data_is_proven(e):
            print(f"No data found for symbol: {symbol}", file=sys.stderr)
            return NO_DATA_EXIT_CODE

        print(f"Error downloading data for {symbol}: {e}", file=sys.stderr)
        return FAILURE_EXIT_CODE


def main():
    parser = argparse.ArgumentParser(description="Download a symbol's daily prices from Yahoo to a CSV file")
    parser.add_argument("symbol")
    parser.add_argument("output_file")
    parser.add_argument("--since", help="first date to fetch (YYYY-MM-DD); the full history without it")
    args = parser.parse_args()

    sys.exit(download_asset_data(args.symbol, args.output_file, args.since))


if __name__ == "__main__":
    main()
