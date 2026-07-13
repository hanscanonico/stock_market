# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::FetchProductionDatabaseUrlService do
  subject(:db_url) { service.call }

  let(:service) { described_class.new }

  before do
    allow(service).to receive(:`)
      .with('fly ssh console -a vantageledger -C "printenv DATABASE_URL"')
      .and_return(fly_output)
  end

  context "with fly prepending an informational line to stdout" do
    let(:fly_output) do
      "No machine specified, using 1853de2c9d24e8 in region cdg\n" \
        "postgres://vantageledger:secret@vantageledger-db.flycast:5432/vantageledger?sslmode=disable\n"
    end

    it "returns only the database URL line" do
      expect(db_url).to eq("postgres://vantageledger:secret@vantageledger-db.flycast:5432/vantageledger?sslmode=disable")
    end

    it "returns a string parseable as a URI with the expected credentials" do
      uri = URI.parse(db_url)
      expect(uri).to have_attributes(user: "vantageledger", password: "secret", path: "/vantageledger")
    end
  end

  context "with clean output containing only the URL" do
    let(:fly_output) { "postgres://user:pass@host:5432/db\n" }

    it "returns the URL" do
      expect(db_url).to eq("postgres://user:pass@host:5432/db")
    end
  end

  context "with a postgresql:// scheme" do
    let(:fly_output) { "postgresql://user:pass@host:5432/db\n" }

    it "returns the URL" do
      expect(db_url).to eq("postgresql://user:pass@host:5432/db")
    end
  end

  context "with output containing no database URL" do
    let(:fly_output) { "Error: app not found\n" }

    it "returns nil" do
      expect(db_url).to be_nil
    end
  end

  context "with empty output" do
    let(:fly_output) { "" }

    it "returns nil" do
      expect(db_url).to be_nil
    end
  end
end
