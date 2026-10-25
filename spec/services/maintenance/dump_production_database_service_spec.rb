# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::DumpProductionDatabaseService do
  let(:dump_file) { Rails.root.join("tmp/dump_production_database_service_spec.pgdump") }
  let(:service) { described_class.new(dump_file:, host: "deploy@prod") }

  after { FileUtils.rm_f(dump_file) }

  it "streams pg_dump from the compose db container over ssh into the dump file" do
    allow(service).to receive(:system) do |*_args, out:|
      File.write(out, "PGDMP")
      true
    end

    expect(service.call).to eq(5)
    expect(service).to have_received(:system)
      .with("ssh", "-o", "ConnectTimeout=10", "deploy@prod", described_class::REMOTE_DUMP, out: dump_file.to_s)
  end

  context "with a failing ssh command" do
    before { allow(service).to receive(:system).and_return(false) }

    it "raises" do
      expect { service.call }.to raise_error(described_class::DumpFailed, /check `ssh deploy@prod`/)
    end
  end

  context "with ssh succeeding but writing nothing" do
    before do
      allow(service).to receive(:system) do |*_args, out:|
        File.write(out, "")
        true
      end
    end

    it "raises" do
      expect { service.call }.to raise_error(described_class::DumpFailed)
    end
  end
end
