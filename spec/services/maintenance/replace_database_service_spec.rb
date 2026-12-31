# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::ReplaceDatabaseService do
  let(:settings) { ActiveRecord::Base.connection_db_config.configuration_hash }
  let(:config) { settings.merge(database: "#{settings[:database]}_replaced") }
  let(:imported) { "#{config[:database]}_import" }
  let(:old) { "#{config[:database]}_old" }
  let(:dir) { Pathname(Dir.mktmpdir) }
  let(:dump_file) { dir.join("dump") }

  def connect(name)
    connection = PG.connect(dbname: name, host: settings[:host], port: settings[:port], user: settings[:username],
                            password: settings[:password])
    connection.set_notice_processor { nil }
    yield connection
  ensure
    connection&.close
  end

  def databases = connect("postgres") { |server| server.exec("SELECT datname FROM pg_database").column_values(0) }
  def emails = connect(config[:database]) { |database| database.exec("SELECT email FROM users").column_values(0) }

  def replace(&) = described_class.call(config: config, dump_file: dump_file, &)

  def anonymize(name) = connect(name) { |database| database.exec("UPDATE users SET email = 'nobody'") }

  # A dump in SQL and a pg_restore that reads it: the real one refuses the dumps of a newer server.
  before do
    dir.join("pg_restore").write(<<~BASH)
      #!/bin/bash
      exec psql --quiet --no-psqlrc --set ON_ERROR_STOP=1 "$1" "$2" --file "${@: -1}"
    BASH
    dir.join("pg_restore").chmod(0o755)
    dump_file.write("CREATE TABLE users (email text); INSERT INTO users VALUES ('theirs');")
    connect("postgres") { |server| server.exec("CREATE DATABASE #{config[:database]}") }
    connect(config[:database]) { |database| database.exec("CREATE TABLE users AS SELECT 'mine' AS email") }
  end

  around do |example|
    path = ENV.fetch("PATH")
    ENV["PATH"] = "#{dir}:#{path}"
    example.run
  ensure
    ENV["PATH"] = path
  end

  after do
    connect("postgres") do |server|
      [config[:database], imported, old].each { |name| server.exec("DROP DATABASE IF EXISTS #{name} WITH (FORCE)") }
    end
    dir.rmtree
  end

  it "puts the dump in place of the database once the block has cleaned it", :aggregate_failures do
    replace do |name|
      expect(emails).to eq(["mine"])
      anonymize(name)
    end

    expect(emails).to eq(["nobody"])
    expect(databases & [imported, old]).to be_empty
  end

  it "keeps the database if the two can't change names", :aggregate_failures do
    # What was renamed first gets its name back.
    allow(PG).to receive(:connect).and_wrap_original do |connect, **options|
      connect.call(**options).tap do |server|
        allow(server).to receive(:exec).and_call_original
        allow(server).to receive(:exec).with(/ALTER DATABASE "\w+_import"/).and_raise(PG::ObjectInUse)
      end
    end

    expect { replace { |name| anonymize(name) } }.to raise_error(PG::ObjectInUse)
    expect(emails).to eq(["mine"])
    expect(databases & [imported, old]).to be_empty
  end

  it "makes the database if there was none" do
    connect("postgres") { |server| server.exec("DROP DATABASE #{config[:database]}") }
    replace { |name| anonymize(name) }

    expect(emails).to eq(["nobody"])
  end

  it "keeps the database, and nothing of the dump, if the cleaning fails", :aggregate_failures do
    expect { replace { raise "stopped" } }.to raise_error("stopped")

    expect(emails).to eq(["mine"])
    expect(databases).not_to include(imported)
  end

  it "does so too if the dump can't be restored", :aggregate_failures do
    dump_file.write("no dump")

    expect { replace { raise "never cleaned" } }.to raise_error(described_class::RestoreFailed)
      .and output(/syntax error/).to_stderr_from_any_process
    expect(emails).to eq(["mine"])
    expect(databases).not_to include(imported)
  end

  it "replaces a database in use, and what an import that was killed left", :aggregate_failures do
    connect("postgres") { |server| [imported, old].each { |name| server.exec("CREATE DATABASE #{name}") } }

    connect(config[:database]) { replace { |name| anonymize(name) } }
    expect(emails).to eq(["nobody"])
  end
end
