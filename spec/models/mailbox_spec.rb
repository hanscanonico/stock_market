# frozen_string_literal: true

require "rails_helper"

RSpec.describe Mailbox do
  describe ".normalize" do
    it "drops the tag after a plus, and the dots of a Gmail name only", :aggregate_failures do
      expect(described_class.normalize("a.nn+news@googlemail.com")).to eq("ann@gmail.com")
      expect(described_class.normalize("a.nn+news@gmail.com")).to eq("ann@gmail.com")
      expect(described_class.normalize("a.nn+news@example.com")).to eq("a.nn@example.com")
    end
  end

  describe ".digest" do
    it "is the same for one mailbox, apart for another, and never the address", :aggregate_failures do
      digest = described_class.digest("ann@example.com")

      expect(described_class.digest("ann+x@example.com")).to eq(digest)
      expect(described_class.digest("bob@example.com")).not_to eq(digest)
      expect(described_class.digest("ann@example.org")).not_to eq(digest)
      expect(digest).to eq(OpenSSL::HMAC.hexdigest("SHA256", described_class.key, "ann@example.com"))
    end
  end
end
