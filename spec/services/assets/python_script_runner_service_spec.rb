# frozen_string_literal: true

require "rails_helper"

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
  end
end
