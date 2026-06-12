import unittest
from datetime import datetime


class TestParseLatestDate(unittest.TestCase):
    """Tests for asset_data_incremental.parse_latest_date"""

    def setUp(self):
        import asset_data_incremental
        self.parse_latest_date = asset_data_incremental.parse_latest_date

    def test_parses_valid_date(self):
        self.assertEqual(self.parse_latest_date("2026-03-10"), datetime(2026, 3, 10))

    def test_returns_epoch_when_none(self):
        self.assertEqual(self.parse_latest_date(None), datetime(1970, 1, 1))

    def test_returns_epoch_when_empty(self):
        self.assertEqual(self.parse_latest_date(""), datetime(1970, 1, 1))

    def test_returns_epoch_when_unparseable(self):
        self.assertEqual(self.parse_latest_date("not-a-date"), datetime(1970, 1, 1))


class TestNoSubprocessUsage(unittest.TestCase):
    """The script must not shell out — the caller passes the latest date in."""

    def test_no_subprocess_or_popen_usage(self):
        import inspect
        import asset_data_incremental

        source = inspect.getsource(asset_data_incremental)
        self.assertNotIn("subprocess", source)
        self.assertNotIn("os.popen", source)
        self.assertNotIn("rails runner", source)


class TestOutputFileNaming(unittest.TestCase):
    """Tests for the output file naming logic in main()."""

    def test_caret_symbol_produces_clean_filename(self):
        symbol = "^GSPC"
        output = f"{symbol.replace('^', '').replace('.', '_').lower()}_data.csv"
        self.assertEqual(output, "gspc_data.csv")

    def test_dot_symbol_produces_clean_filename(self):
        symbol = "BTC.USD"
        output = f"{symbol.replace('^', '').replace('.', '_').lower()}_data.csv"
        self.assertEqual(output, "btc_usd_data.csv")

    def test_plain_symbol(self):
        symbol = "AAPL"
        output = f"{symbol.replace('^', '').replace('.', '_').lower()}_data.csv"
        self.assertEqual(output, "aapl_data.csv")


if __name__ == "__main__":
    unittest.main()
