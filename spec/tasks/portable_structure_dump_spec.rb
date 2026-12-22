# frozen_string_literal: true

require "rails_helper"

RSpec.describe PortableStructureDump do
  let(:config) { ActiveRecord::Base.connection_db_config }
  let(:postgres_tasks) { instance_double(ActiveRecord::Tasks::PostgreSQLDatabaseTasks) }

  before do
    allow(ActiveRecord::Tasks::PostgreSQLDatabaseTasks).to receive(:new).and_return(postgres_tasks)
    allow(postgres_tasks).to receive(:structure_dump) do |path, *|
      File.write(path, "SET lock_timeout = 0;\nSET transaction_timeout = 0;\nCREATE TABLE a ();\n")
    end
  end

  it "keeps the setting older servers reject out of every structure dump" do
    Tempfile.create("structure.sql") do |file|
      ActiveRecord::Tasks::DatabaseTasks.structure_dump(config, file.path)

      expect(File.read(file.path)).to eq("SET lock_timeout = 0;\nCREATE TABLE a ();\n")
    end
  end
end
