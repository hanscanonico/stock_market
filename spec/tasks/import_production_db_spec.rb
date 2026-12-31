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

  context "with a failing ssh dump" do
    before do
      allow($stdin).to receive(:gets).and_return("y\n")
      allow(Maintenance::DumpProductionDatabaseService).to receive(:call)
        .and_raise(Maintenance::DumpProductionDatabaseService::DumpFailed, "pg_dump over ssh failed")
    end

    it "aborts before touching the local database" do
      expect { task.invoke }.to raise_error(SystemExit, "pg_dump over ssh failed")
        .and output(/Dumping production database over ssh/).to_stdout
        .and output("pg_dump over ssh failed\n").to_stderr
    end
  end

  context "with a dump restored beside the development database" do
    before do
      allow($stdin).to receive(:gets).and_return("y\n")
      allow(Maintenance::DumpProductionDatabaseService).to receive(:call).and_return(1)
      allow(Maintenance::ReplaceDatabaseService).to receive(:call).and_yield("restored_beside")
      allow(ActiveRecord::Base).to receive(:establish_connection)
      allow(ActiveRecord::Base.connection_handler).to receive(:clear_all_connections!)
      allow(Maintenance::SanitizeImportedUsersService).to receive(:call).and_return(2)
    end

    it "cleans that one, never the database in use", :aggregate_failures do
      expect { task.invoke }.to output(/2 users sanitized/).to_stdout

      expect(ActiveRecord::Base).to have_received(:establish_connection).with(hash_including(database: "restored_beside")).ordered
      expect(Maintenance::SanitizeImportedUsersService).to have_received(:call).ordered
    end
  end
end
