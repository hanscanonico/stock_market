import contextlib
import datetime
import io
import os
import tempfile
import unittest
from unittest import mock

import pandas as pd
from yfinance.exceptions import YFPricesMissingError, YFRateLimitError, YFTzMissingError

import asset_data

ONE_ROW = pd.DataFrame({"Close": [1.0]}, index=pd.to_datetime(["2026-01-02"]))
YAHOO_HEALTHY = {"return_value": ONE_ROW}


class DownloadTestCase(unittest.TestCase):
    def download(self, symbol_history, control_history=YAHOO_HEALTHY, since=None, metadata=None):
        output_dir = tempfile.TemporaryDirectory()
        self.addCleanup(output_dir.cleanup)
        self.output_file = os.path.join(output_dir.name, "out.csv")
        self.stdout, self.stderr = io.StringIO(), io.StringIO()
        self.symbol_ticker = mock.Mock(
            history_metadata=metadata or {}, **{f"history.{key}": value for key, value in symbol_history.items()}
        )
        control_ticker = mock.Mock(**{f"history.{key}": value for key, value in control_history.items()})
        tickers = {"NOPE": self.symbol_ticker, "^GSPC": control_ticker}
        with mock.patch("asset_data.yf.Ticker", side_effect=tickers.__getitem__):
            with contextlib.redirect_stdout(self.stdout), contextlib.redirect_stderr(self.stderr):
                return asset_data.download_asset_data("NOPE", self.output_file, since)


class TestDownloadExitCodes(DownloadTestCase):
    """The exit code is the contract with PriceSources::PythonScriptRunnerService."""

    def assert_no_data(self, exit_code):
        self.assertEqual(exit_code, 3)
        self.assertEqual(self.stderr.getvalue().strip(), "No data found for symbol: NOPE")
        self.assertFalse(os.path.exists(self.output_file))

    def assert_retryable(self, exit_code, reason):
        self.assertEqual(exit_code, 1)
        self.assertIn(reason, self.stderr.getvalue())
        self.assertFalse(os.path.exists(self.output_file))

    def test_missing_timezone_with_the_control_healthy_is_no_data(self):
        self.assert_no_data(self.download({"side_effect": YFTzMissingError("NOPE")}))

    def test_yahoo_saying_no_data_on_the_chart_request_is_no_data(self):
        error = YFPricesMissingError("NOPE", '(Yahoo error = "No data found, symbol may be delisted")')
        self.assert_no_data(self.download({"side_effect": error}))

    def test_yahoo_server_error_on_the_chart_request_stays_retryable_with_the_control_healthy(self):
        error = YFPricesMissingError("NOPE", '(Yahoo error = "Internal Server Error")')
        self.assert_retryable(self.download({"side_effect": error}), "Internal Server Error")

    def test_unexplained_missing_prices_with_the_control_healthy_is_no_data(self):
        error = YFPricesMissingError("NOPE", "(1d 2026-08-11 -> 2026-10-31)")
        self.assert_no_data(self.download({"side_effect": error}))

    def test_unexplained_missing_prices_during_yahoo_server_errors_stay_retryable(self):
        exit_code = self.download(
            {"side_effect": YFPricesMissingError("NOPE", "(1d 2026-08-11 -> 2026-10-31)")},
            control_history={"side_effect": ConnectionError("curl: (7) Failed to connect")},
        )
        self.assert_retryable(exit_code, "no price data found")

    def test_a_yahoo_status_code_stays_retryable_with_the_control_healthy(self):
        error = YFPricesMissingError("NOPE", "(Yahoo status_code = 503)")
        self.assert_retryable(self.download({"side_effect": error}), "503")

    def test_empty_frame_stays_retryable_with_the_control_healthy(self):
        self.assert_retryable(self.download({"return_value": pd.DataFrame()}), "empty response")

    def test_missing_timezone_during_yahoo_server_errors_stays_retryable(self):
        exit_code = self.download(
            {"side_effect": YFTzMissingError("NOPE")},
            control_history={"side_effect": YFPricesMissingError("^GSPC", '(Yahoo error = "Internal Server Error")')},
        )
        self.assert_retryable(exit_code, "possibly delisted")
        self.assertIn("^GSPC failed too", self.stderr.getvalue())

    def test_missing_timezone_while_the_control_cannot_connect_stays_retryable(self):
        exit_code = self.download(
            {"side_effect": YFTzMissingError("NOPE")},
            control_history={"side_effect": ConnectionError("curl: (7) Failed to connect")},
        )
        self.assert_retryable(exit_code, "possibly delisted")

    def test_missing_timezone_while_the_control_is_empty_stays_retryable(self):
        exit_code = self.download({"side_effect": YFTzMissingError("NOPE")}, control_history={"return_value": pd.DataFrame()})
        self.assert_retryable(exit_code, "possibly delisted")

    def test_asks_yfinance_to_raise_so_an_outage_cannot_look_like_an_empty_frame(self):
        self.download({"return_value": ONE_ROW})
        self.assertIs(self.symbol_ticker.history.call_args.kwargs["raise_errors"], True)

    def test_a_since_date_asks_yfinance_for_that_start_and_still_raises(self):
        self.download({"return_value": ONE_ROW}, since="2026-03-04")
        self.assertEqual(self.symbol_ticker.history.call_args.kwargs, {"start": "2026-03-04", "raise_errors": True})

    def test_without_a_since_date_asks_for_the_full_history(self):
        self.download({"return_value": ONE_ROW})
        self.assertEqual(self.symbol_ticker.history.call_args.kwargs, {"period": "max", "raise_errors": True})

    def test_an_incremental_outage_is_retryable(self):
        exit_code = self.download({"side_effect": ConnectionError("curl: (7) Failed to connect")}, since="2026-03-04")
        self.assert_retryable(exit_code, "Failed to connect")

    def test_an_incremental_empty_frame_is_retryable(self):
        self.assert_retryable(self.download({"return_value": pd.DataFrame()}, since="2026-03-04"), "empty response")

    def test_a_dead_symbol_on_an_incremental_fetch_is_no_data(self):
        error = YFPricesMissingError("NOPE", "(1d 2026-08-11 -> 2026-10-31)")
        self.assert_no_data(self.download({"side_effect": error}, since="2026-08-11"))

    def test_network_error_is_a_generic_failure_explained_on_stderr(self):
        exit_code = self.download({"side_effect": ConnectionError("curl: (7) Failed to connect")})
        self.assert_retryable(exit_code, "Failed to connect")

    def test_rate_limit_is_a_generic_failure(self):
        self.assertEqual(self.download({"side_effect": YFRateLimitError()}), 1)

    def test_success_writes_the_file_and_exits_zero(self):
        self.assertEqual(self.download({"return_value": ONE_ROW}), 0)
        self.assertTrue(os.path.exists(self.output_file))


def local_midnight(day, tz):
    return pd.Timestamp(day.isoformat(), tz=tz)


class TestDownloadedRows(DownloadTestCase):
    """The CSV is the row contract with PriceSources::CsvRowsService."""

    def bars(self, days, tz, close=11.0, dividends=0.0):
        index = pd.DatetimeIndex([local_midnight(day, tz) for day in days], name="Date")
        columns = {"Open": 10.0, "High": 12.0, "Low": 9.0, "Close": close, "Volume": 5,
                   "Dividends": dividends, "Stock Splits": 0.0}
        return {"return_value": pd.DataFrame(columns, index=index)}

    def session(self, opens, closes):
        return {"currentTradingPeriod": {"regular": {"start": int(opens.timestamp()), "end": int(closes.timestamp())}}}

    def session_as_yfinance_1_gives_it(self, opens, closes):
        return {"currentTradingPeriod": {"regular": {"start": opens, "end": closes}}}

    def written(self):
        return pd.read_csv(self.output_file)

    def written_days(self):
        return [day[:10] for day in self.written()["Date"]]

    def test_drops_the_bar_of_a_session_still_trading_in_the_exchange_timezone(self):
        tz = "Australia/Sydney"
        today = pd.Timestamp.now(tz=tz).date()
        yesterday = today - datetime.timedelta(days=1)
        opens = local_midnight(today, tz) + pd.Timedelta(hours=10)
        closes = local_midnight(today, tz) + pd.Timedelta(hours=23, minutes=59)

        self.download(self.bars([yesterday, today], tz), metadata=self.session(opens, closes))

        self.assertEqual(self.written_days(), [yesterday.isoformat()])

    def test_reads_session_times_given_as_timestamps(self):
        tz = "America/New_York"
        today = pd.Timestamp.now(tz=tz).date()
        yesterday = today - datetime.timedelta(days=1)
        opens = local_midnight(today, tz)

        self.download(self.bars([yesterday, today], tz),
                      metadata=self.session_as_yfinance_1_gives_it(opens, opens + pd.Timedelta(hours=23, minutes=59)))

        self.assertEqual(self.written_days(), [yesterday.isoformat()])

    def test_keeps_the_bar_of_a_session_that_has_closed(self):
        yesterday = pd.Timestamp.now(tz="UTC").date() - datetime.timedelta(days=1)
        opens = local_midnight(yesterday, "UTC")
        closes = opens + pd.Timedelta(hours=23, minutes=59)

        self.download(self.bars([yesterday - datetime.timedelta(days=1), yesterday], "UTC"),
                      metadata=self.session(opens, closes))

        self.assertEqual(len(self.written()), 2)

    def test_a_fetch_holding_only_an_unfinished_session_is_retryable(self):
        today = pd.Timestamp.now(tz="UTC").date()
        opens = local_midnight(today, "UTC")

        exit_code = self.download(self.bars([today], "UTC"),
                                  metadata=self.session(opens, opens + pd.Timedelta(hours=23, minutes=59)))

        self.assertEqual(exit_code, 1)
        self.assertIn("only an unfinished session", self.stderr.getvalue())
        self.assertFalse(os.path.exists(self.output_file))

    def test_writes_the_currency_the_rows_are_quoted_in(self):
        self.download(self.bars([datetime.date(2026, 1, 2)], "UTC"), metadata={"currency": "USD"})

        self.assertEqual(list(self.written()["Currency"]), ["USD"])

    def test_converts_pence_to_pounds(self):
        self.download(self.bars([datetime.date(2026, 1, 2)], "Europe/London", close=4976.3, dividends=12.0),
                      metadata={"currency": "GBp"})

        row = self.written().iloc[0]
        self.assertAlmostEqual(row["Close"], 49.763)
        self.assertAlmostEqual(row["Dividends"], 0.12)
        self.assertEqual(row["Currency"], "GBP")

    def test_leaves_out_the_currency_column_when_yahoo_names_none(self):
        self.download(self.bars([datetime.date(2026, 1, 2)], "UTC"))

        self.assertNotIn("Currency", self.written().columns)


if __name__ == "__main__":
    unittest.main()
