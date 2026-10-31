# frozen_string_literal: true

require "rails_helper"
require "timeout"

RSpec.describe PriceSources::PythonScriptRunnerService do
  describe ".call" do
    context "when the process exits zero" do
      it "returns nil" do
        expect(described_class.call(timeout: 5, command: ["true"])).to be_nil
      end
    end

    context "when the process exits non-zero" do
      it "raises with the exit code" do
        expect do
          described_class.call(timeout: 5, command: ["sh", "-c", "exit 4"])
        end.to raise_error(PriceSources::FetchError, /exited with code 4/)
      end

      it "includes captured stderr in the error message" do
        expect do
          described_class.call(timeout: 5, command: ["sh", "-c", "echo boom >&2; exit 1"])
        end.to raise_error(PriceSources::FetchError, /boom/)
      end
    end

    context "when warnings precede the reason on stderr" do
      let(:noisy_failure) { "head -c 2000 /dev/zero | tr '\\0' x >&2; echo >&2; echo 'Yahoo 503' >&2; exit 1" }

      it "keeps the reason within the 1000 characters an attempt row stores" do
        expect { described_class.call(timeout: 5, command: ["sh", "-c", noisy_failure]) }
          .to raise_error(PriceSources::FetchError) { |error|
            expect(error.message.truncate(1000)).to end_with("Yahoo 503")
          }
      end

      it "keeps the lines ahead of the reason that fit" do
        multi_line = "echo 'File asset_data.py, line 3' >&2; echo 'ImportError: yfinance' >&2; exit 1"
        expect { described_class.call(timeout: 5, command: ["sh", "-c", multi_line]) }
          .to raise_error(PriceSources::FetchError, /— File asset_data\.py, line 3\nImportError: yfinance\z/)
      end
    end

    context "when the process exits with the no-data code" do
      let(:noisy_no_data) { "echo 'HTTP Error 404:' >&2; echo 'No data found for symbol: NOPE' >&2; exit 3" }

      it "raises a NoDataError carrying the script's reason alone" do
        expect do
          described_class.call(timeout: 5, command: ["sh", "-c", noisy_no_data])
        end.to raise_error(PriceSources::NoDataError, "No data found for symbol: NOPE")
      end

      it "agrees with the exit code asset_data.py uses" do
        script = Rails.root.join("asset_data.py").read
        expect(script).to match(/^NO_DATA_EXIT_CODE = #{described_class::NO_DATA_EXIT_CODE}\b/)
      end

      context "when the script gave no reason" do
        it "falls back to the exit code" do
          expect do
            described_class.call(timeout: 5, command: ["sh", "-c", "exit 3"])
          end.to raise_error(PriceSources::NoDataError, /exited with code 3/)
        end
      end
    end

    context "when the process runs longer than the timeout" do
      it "raises a timeout error without hanging" do
        expect do
          described_class.call(timeout: 1, command: ["sleep", "30"])
        end.to raise_error(PriceSources::FetchError, /Timeout after 1s/)
      end
    end

    context "when the process ignores SIGTERM" do
      let(:deaf_to_term) { [RbConfig.ruby, "-e", "Signal.trap('TERM') {}; sleep 30"] }

      before { stub_const("#{described_class}::KILL_GRACE", 1) }

      it "escalates to SIGKILL and returns promptly" do
        Timeout.timeout(10) do
          expect do
            described_class.call(timeout: 1, command: deaf_to_term)
          end.to raise_error(PriceSources::FetchError, /Timeout after 1s \(killed with SIGKILL\)/)
        end
      end
    end

    context "when the command cannot be started" do
      let(:pipe) { IO.pipe }

      before { allow(IO).to receive(:pipe).and_return(pipe) }

      it "raises a start failure" do
        expect do
          described_class.call(timeout: 5, command: ["/nonexistent/python"])
        end.to raise_error(PriceSources::FetchError, /Failed to start/)
      end

      it "closes both ends of the stderr pipe" do
        expect do
          described_class.call(timeout: 5, command: ["/nonexistent/python"])
        end.to raise_error(PriceSources::FetchError)

        expect(pipe.map(&:closed?)).to all(be(true))
      end
    end
  end
end
