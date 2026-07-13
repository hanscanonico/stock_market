# frozen_string_literal: true

require "rails_helper"

RSpec.describe "db:import_production rake task" do
  let(:task) { Rake::Task["db:import_production"] }

  before do
    task.reenable
  end

  it "is defined" do
    expect(task).to be_a(Rake::Task)
  end

  context "without an explicit \"y\" confirmation" do
    before do
      allow($stdin).to receive(:gets).and_return("n\n")
    end

    it "aborts before touching anything" do
      expect { task.invoke }.to raise_error(SystemExit, "Aborted.")
        .and output(/DROP your local development database/).to_stdout
        .and output("Aborted.\n").to_stderr
    end
  end

  context "with an empty confirmation" do
    before do
      allow($stdin).to receive(:gets).and_return("\n")
    end

    it "aborts before touching anything" do
      expect { task.invoke }.to raise_error(SystemExit, "Aborted.")
        .and output(/DROP your local development database/).to_stdout
        .and output("Aborted.\n").to_stderr
    end
  end

  context "with no database URL found in the fly output" do
    before do
      allow($stdin).to receive(:gets).and_return("y\n")
      allow(Maintenance::FetchProductionDatabaseUrlService).to receive(:call).and_return(nil)
    end

    it "aborts before touching anything" do
      expect { task.invoke }.to raise_error(SystemExit, "Failed to fetch DATABASE_URL from production")
        .and output(/Fetching production credentials/).to_stdout
        .and output("Failed to fetch DATABASE_URL from production\n").to_stderr
    end
  end

  context "with a database URL fetched from production" do
    before do
      allow($stdin).to receive(:gets).and_return("y\n")
      allow(Maintenance::FetchProductionDatabaseUrlService).to receive(:call)
        .and_return("postgres://vantageledger:secret@vantageledger-db.flycast:5432/vantageledger?sslmode=disable")
      # Make the proxy port appear already in use so the task aborts right
      # after parsing the URL, before spawning any real fly/pg processes
      allow(TCPSocket).to receive(:new).with("localhost", 15_432).and_return(instance_double(TCPSocket, close: nil))
    end

    it "parses the URL without error and proceeds to the proxy step" do
      expect { task.invoke }.to raise_error(SystemExit, /Port 15432 is already in use/)
        .and output(/Fetching production credentials/).to_stdout
        .and output(/Port 15432 is already in use/).to_stderr
    end
  end
end
