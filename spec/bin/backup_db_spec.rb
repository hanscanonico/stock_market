# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "bin/backup_db" do
  let(:dir) { Pathname(Dir.mktmpdir) }
  let(:backups) { dir.join("backups").tap(&:mkpath) }
  let(:calls) { dir.join("calls") }

  # Stands in for docker: notes its arguments, plays pg_dump, and fails on the command that FAILS names.
  let(:docker) do
    <<~BASH
      #!/bin/bash
      echo "$*" >> "$CALLS"
      if [ -n "$FAILS" ] && [[ "$*" == *" $FAILS "* ]]; then exit 1; fi
      case "$*" in
        *" pg_dump "*) echo "all the rows" ;;
        *" pg_restore "*) echo "restored: $(cat)" >> "$CALLS" ;;
      esac
    BASH
  end

  before do
    dir.join("docker").write(docker)
    dir.join("docker").chmod(0o755)
    { "vantageledger_2026-12-01_0115.dump" => 20, "vantageledger_2026-12-20_0115.dump" => 2 }.each do |name, days|
      backups.join(name).write("older")
      File.utime(days.days.ago.to_time, days.days.ago.to_time, backups.join(name))
    end
  end

  after { dir.rmtree }

  def run(fails: "")
    env = { "PATH" => "#{dir}:#{ENV.fetch('PATH')}", "BACKUP_DIR" => backups.to_s, "CALLS" => calls.to_s, "FAILS" => fails }
    _, status = Open3.capture2e(env, Rails.root.join("bin/backup_db").to_s)
    status
  end

  def files = backups.children.map { it.basename.to_s }.sort

  it "keeps a dump under its name once it is restored, notes it and drops those of over two weeks", :aggregate_failures do
    expect(run).to be_success

    name = (files - ["vantageledger_2026-12-20_0115.dump"]).sole
    expect(name).to match(/\Avantageledger_\d{4}-\d\d-\d\d_\d{4}\.dump\z/)
    expect(backups.join(name)).to have_attributes(read: "all the rows\n", stat: have_attributes(mode: 0o100600))
    expect(calls.read).to match(/^restored: all the rows$.*INSERT INTO database_backups .*'#{name}'.*^rm --force --volumes/m)
  end

  %w[pg_dump pg_restore].each do |command|
    it "leaves only the older backups, all of them, and no note if #{command} fails", :aggregate_failures do
      expect(run(fails: command)).not_to be_success

      expect(files).to eq(%w[vantageledger_2026-12-01_0115.dump vantageledger_2026-12-20_0115.dump])
      expect(calls.read).not_to include("INSERT")
      expect(calls.readlines.last).to start_with("rm --force --volumes")
    end
  end
end
