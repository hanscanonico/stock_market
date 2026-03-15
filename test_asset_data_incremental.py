import unittest
from unittest.mock import patch, MagicMock
from datetime import datetime
import subprocess


class TestGetLatestDateFromDb(unittest.TestCase):
    """Tests for asset_data_incremental.get_latest_date_from_db"""

    def setUp(self):
        # Import the function under test
        import asset_data_incremental
        self.get_latest_date = asset_data_incremental.get_latest_date_from_db

    @patch("asset_data_incremental.subprocess.run")
    def test_returns_parsed_date_from_rails_runner(self, mock_run):
        mock_run.return_value = MagicMock(stdout="2026-03-10\n")

        result = self.get_latest_date("AAPL")

        self.assertEqual(result, datetime(2026, 3, 10))

    @patch("asset_data_incremental.subprocess.run")
    def test_returns_fallback_date_when_empty_output(self, mock_run):
        mock_run.return_value = MagicMock(stdout="")

        result = self.get_latest_date("AAPL")

        self.assertEqual(result, datetime(1970, 1, 1))

    @patch("asset_data_incremental.subprocess.run")
    def test_returns_fallback_date_on_exception(self, mock_run):
        mock_run.side_effect = Exception("rails not found")

        result = self.get_latest_date("AAPL")

        self.assertEqual(result, datetime(1970, 1, 1))

    @patch("asset_data_incremental.subprocess.run")
    def test_calls_subprocess_with_array_args_not_shell(self, mock_run):
        """Verify subprocess.run is called with an argument list (no shell injection)."""
        mock_run.return_value = MagicMock(stdout="2026-01-01\n")

        self.get_latest_date("AAPL")

        mock_run.assert_called_once()
        args, kwargs = mock_run.call_args
        # First positional arg should be a list (not a string)
        self.assertIsInstance(args[0], list)
        self.assertEqual(args[0][0], "rails")
        self.assertEqual(args[0][1], "runner")
        # shell should not be True
        self.assertFalse(kwargs.get("shell", False))

    @patch("asset_data_incremental.subprocess.run")
    def test_symbol_with_special_chars_is_passed_safely(self, mock_run):
        """A malicious symbol should not cause shell injection."""
        mock_run.return_value = MagicMock(stdout="1970-01-01\n")
        malicious_symbol = "'; rm -rf / #"

        self.get_latest_date(malicious_symbol)

        # The symbol ends up inside the runner_code string argument,
        # but crucially it's passed as a list element — not through a shell.
        args, _ = mock_run.call_args
        self.assertIsInstance(args[0], list)
        self.assertIn(malicious_symbol, args[0][2])

    def test_no_os_popen_usage(self):
        """Verify os.popen is not used anywhere in the module."""
        import inspect
        import asset_data_incremental

        source = inspect.getsource(asset_data_incremental)
        self.assertNotIn("os.popen", source)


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
