# frozen_string_literal: true

require "rails_helper"

# Test class to include the concern
class TestDateParsingController < ApplicationController
  include DateParsing

  # Expose the private method for testing
  def test_parse_date(date_string)
    parse_date(date_string)
  end
end

RSpec.describe DateParsing do
  let(:controller) { TestDateParsingController.new }

  describe "#parse_date" do
    context "with valid date strings" do
      it "parses ISO format date" do
        expect(controller.test_parse_date("2025-01-15")).to eq(Date.new(2025, 1, 15))
      end

      it "parses date with different formats" do
        expect(controller.test_parse_date("2025/01/15")).to eq(Date.new(2025, 1, 15))
      end

      it "parses date at beginning of year" do
        expect(controller.test_parse_date("2025-01-01")).to eq(Date.new(2025, 1, 1))
      end

      it "parses date at end of year" do
        expect(controller.test_parse_date("2025-12-31")).to eq(Date.new(2025, 12, 31))
      end

      it "parses leap year date" do
        expect(controller.test_parse_date("2024-02-29")).to eq(Date.new(2024, 2, 29))
      end
    end

    context "with invalid date strings" do
      it "returns nil for invalid date format" do
        expect(controller.test_parse_date("invalid-date")).to be_nil
      end

      it "returns nil for completely random string" do
        expect(controller.test_parse_date("not a date")).to be_nil
      end

      it "returns nil for invalid day in month" do
        expect(controller.test_parse_date("2025-02-30")).to be_nil
      end

      it "returns nil for invalid leap year date" do
        expect(controller.test_parse_date("2025-02-29")).to be_nil
      end
    end

    context "with nil or blank input" do
      it "returns nil for nil" do
        expect(controller.test_parse_date(nil)).to be_nil
      end

      it "returns nil for empty string" do
        expect(controller.test_parse_date("")).to be_nil
      end

      it "returns nil for whitespace string" do
        expect(controller.test_parse_date("   ")).to be_nil
      end
    end
  end
end
