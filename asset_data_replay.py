"""Replays a recorded chart answer through yfinance and asset_data.py, with every socket call refused.

bin/rails yahoo:compare uses it to process the Ruby adapter's own answer the Python way (STO-99).
"""
import argparse
import json
import os
import socket
import sys
import types


def refuse_network(*args, **kwargs):
    raise RuntimeError("asset_data_replay.py never touches the network")


socket.socket.connect = refuse_network
socket.socket.connect_ex = refuse_network
socket.create_connection = refuse_network
socket.getaddrinfo = refuse_network

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import pandas as pd  # noqa: E402
import yfinance as yf  # noqa: E402
import yfinance.scrapers.history as yf_history  # noqa: E402
from yfinance.base import TickerBase  # noqa: E402
from yfinance.data import YfData  # noqa: E402

import asset_data  # noqa: E402


class RecordedResponse:
    status_code = 200

    def __init__(self, text):
        self.text = text

    def json(self):
        return json.loads(self.text)


def replay(body, symbol, now):
    result = ((json.loads(body).get("chart") or {}).get("result") or [None])[0] or {}
    timezone = (result.get("meta") or {}).get("exchangeTimezoneName")
    YfData.get = YfData.cache_get = lambda self, url, params=None, timeout=30: RecordedResponse(body)
    TickerBase._get_ticker_tz = lambda self, timeout: timezone
    yf_history._time = types.SimpleNamespace(time=lambda: now)

    ticker = yf.Ticker(symbol)
    try:
        data = ticker.history(period="max", raise_errors=True)
        metadata = ticker.history_metadata or {}
    except Exception as e:
        if isinstance(e, yf.exceptions.YFPricesMissingError) and asset_data.YAHOO_NO_DATA_REASON in str(e):
            return "NO_DATA", None
        return ("NO_BARS", None) if asset_data.is_unexplained(e) else (f"ERROR {type(e).__name__}: {e}", None)
    if data.empty:
        return "NO_BARS", None
    data = asset_data.finished_sessions(data, metadata, pd.Timestamp(now, unit="s", tz="UTC"))
    if data.empty:
        return "UNFINISHED", None
    return "ROWS", asset_data.with_currency(data, metadata.get("currency"))


def main():
    parser = argparse.ArgumentParser(description="Replay a recorded chart answer through yfinance offline")
    parser.add_argument("answer_file")
    parser.add_argument("symbol")
    parser.add_argument("output_file")
    parser.add_argument("--now", type=int, required=True, help="the epoch second the request went out")
    args = parser.parse_args()

    with open(args.answer_file) as f:
        outcome, data = replay(f.read(), args.symbol, args.now)
    if data is not None:
        data.to_csv(args.output_file)
    print(outcome)


if __name__ == "__main__":
    main()
