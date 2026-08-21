# frozen_string_literal: true

require "rails_helper"
require "timeout"

RSpec.describe Assets::PythonScriptRunnerService do
  describe ".call" do
    context "when the process exits zero" do
      it "returns nil" do
        expect(described_class.call(timeout: 5, command: ["true"])).to be_nil
      end
    end

    context "when the process exits non-zero" do
      it "raises with the exit code" do
        expect do
          described_class.call(timeout: 5, command: ["sh", "-c", "exit 3"])
        end.to raise_error(described_class::Error, /exited with code 3/)
      end

      it "includes captured stderr in the error message" do
        expect do
          described_class.call(timeout: 5, command: ["sh", "-c", "echo boom >&2; exit 1"])
        end.to raise_error(described_class::Error, /boom/)
      end
    end

    context "when the process runs longer than the timeout" do
      it "raises a timeout error without hanging" do
        expect do
          described_class.call(timeout: 1, command: ["sleep", "30"])
        end.to raise_error(described_class::Error, /Timeout after 1s/)
      end
    end

    context "when the process ignores SIGTERM" do
      let(:deaf_to_term) { [RbConfig.ruby, "-e", "Signal.trap('TERM') {}; sleep 30"] }

      before { stub_const("#{described_class}::KILL_GRACE", 1) }

      it "escalates to SIGKILL and returns promptly" do
        Timeout.timeout(10) do
          expect do
            described_class.call(timeout: 1, command: deaf_to_term)
          end.to raise_error(described_class::Error, /Timeout after 1s \(killed with SIGKILL\)/)
        end
      end
    end

    context "when the command cannot be started" do
      let(:pipe) { IO.pipe }

      before { allow(IO).to receive(:pipe).and_return(pipe) }

      it "raises a start failure" do
        expect do
          described_class.call(timeout: 5, command: ["/nonexistent/python"])
        end.to raise_error(described_class::Error, /Failed to start/)
      end

      it "closes both ends of the stderr pipe" do
        expect do
          described_class.call(timeout: 5, command: ["/nonexistent/python"])
        end.to raise_error(described_class::Error)

        expect(pipe.map(&:closed?)).to all(be(true))
      end
    end
  end
end
