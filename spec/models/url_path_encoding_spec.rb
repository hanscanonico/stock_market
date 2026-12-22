# frozen_string_literal: true

require "rails_helper"

RSpec.describe UrlPathEncoding do
  describe ".encode_path_segment" do
    subject(:encode) { described_class.encode_path_segment(symbol) }

    context "with = (sub-delimiter)" do
      let(:symbol) { "CL=F" }

      it "leaves = literal (not encoded as %3D)" do
        expect(encode).to eq("CL=F")
      end
    end

    context "with ^ (not a valid pchar)" do
      let(:symbol) { "^GSPC" }

      it "encodes ^ as %5E" do
        expect(encode).to eq("%5EGSPC")
      end
    end

    context "with / (path separator)" do
      let(:symbol) { "USD/EUR" }

      it "encodes / as %2F" do
        expect(encode).to eq("USD%2FEUR")
      end
    end

    context "with + (valid pchar sub-delimiter)" do
      let(:symbol) { "CL+F" }

      it "leaves + literal (not treated as a space)" do
        expect(encode).to eq("CL+F")
      end
    end

    context "with a letter outside ASCII" do
      let(:symbol) { "été" }

      it "encodes its UTF-8 bytes" do
        expect(encode).to eq("%C3%A9t%C3%A9")
      end
    end

    context "with - and . (unreserved chars)" do
      let(:symbol) { "BTC-USD" }

      it "leaves them literal" do
        expect(encode).to eq("BTC-USD")
      end
    end
  end
end
