# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "bin/backup_db" do
  let(:dir) { Pathname(Dir.mktmpdir) }
  let(:backups) { dir.join("backups").tap(&:mkpath) }
  let(:older) { %w[vantageledger_2026-12-01_0115.dump vantageledger_2026-12-20_0115.dump] }

  # What the script finds on the host. This docker notes its arguments and fails on the command that FAILS names.
  let(:tools) do
    { "docker" => <<~BASH, "df" => 'echo; echo "disk 1 1 $FREE_KB 1% /"', "flock" => "exit $LOCKED", "sleep" => "exit 0" }
      echo "$*" >> "$CALLS"
      [[ -n "$FAILS" && " $* " == *" $FAILS "* ]] && exit 1
      case "$*" in
        *" pg_dump "*) echo "all the rows" ;;
        *" pg_isready "*) [ "$(grep -c pg_isready "$CALLS")" -gt 1 ] ;;
        *" pg_restore "*) echo "restored: $(cat)" >> "$CALLS" ;;
        *"FROM users"*) echo "$USERS" ;;
      esac
    BASH
  end

  let(:bucket) { "" }

  before do
    dir.join("env").write("BACKUP_COPY_URL=#{bucket}")
    tools.each { |name, code| dir.join(name).write("#!/bin/bash\n#{code}\n") && dir.join(name).chmod(0o755) }
    older.zip([16, 13]).each do |name, days|
      backups.join(name).write("older")
      written = backups.join(name).mtime # by the system's clock, which the script reads: CLOCK_AT moves Ruby's alone
      backups.join(name).utime(written - days.days, written - days.days)
    end
  end

  after { dir.rmtree }

  def run(*command, **changes)
    env = { "PATH" => "#{dir}:#{ENV.fetch('PATH')}", "BACKUP_DIR" => backups.to_s, "CALLS" => dir.join("calls").to_s,
            "FAILS" => "", "USERS" => "4", "FREE_KB" => "20000000", "LOCKED" => "0", "ENV_FILE" => dir.join("env").to_s }
    Open3.capture2e(env.merge(changes.transform_keys(&:to_s)), *command, Rails.root.join("bin/backup_db").to_s).last
  end

  def files = backups.glob("*").map { it.basename.to_s }.sort

  def calls = dir.join("calls").then { it.exist? ? it.read : "" }

  it "keeps a dump under its name once it is restored, notes it and drops those of over two weeks", :aggregate_failures do
    expect(run).to be_success

    name = (files - older).sole
    expect(files - [name]).to eq([older.last])
    expect(name).to match(/\Avantageledger_\d{4}-\d\d-\d\d_\d{4}\.dump\z/)
    expect(backups.join(name)).to have_attributes(read: "all the rows\n", stat: have_attributes(mode: 0o100600))
    expect(calls).to match(/^restored: all the rows$.*FROM users$.*INSERT INTO database_backups .*'#{name}'/m)
  end

  it "tries the dump in a server of its own, which it removes before, in case one was left, and after", :aggregate_failures do
    run

    expect(calls).to match(/^run .*--network none --memory 1g --memory-swap 1g --cpus 2 .*wal_level=minimal/)
    expect(calls).to match(/^exec .*pg_restore --single-transaction/)
    expect(calls.lines.values_at(0, -1)).to all(start_with("rm --force --volumes vantageledger-backup-trial"))
  end

  { "the dump fails" => { FAILS: "pg_dump" }, "the trial server fails" => { FAILS: "run" },
    "the restore fails" => { FAILS: "pg_restore" }, "the restored users are gone" => { USERS: "0" },
    "the disk is nearly full" => { FREE_KB: "9000000" } }.each do |trouble, changes|
    it "leaves the older backups, all of them, and no note if #{trouble}", :aggregate_failures do
      expect(run(**changes)).not_to be_success
      expect(files).to eq(older)
      expect(calls).not_to include("INSERT")
    end
  end

  context "with a bucket for copies" do
    let(:bucket) { "https://bucket.invalid/copies" }
    let(:tools) { super().merge("curl" => 'echo "curl $*" >> "$CALLS"; exit "${REFUSED:-0}"') }

    it "sends the backup there last, once it counts", :aggregate_failures do
      expect(run).to be_success

      name = (files - older).sole
      expect(calls).to match(%r{INSERT .*^curl .*--upload-file #{backups}/#{name} .*UPDATE .*'#{name}'}m)
    end

    it "keeps the backup, and says that it failed, if the bucket refuses the copy", :aggregate_failures do
      expect(run(REFUSED: "22")).not_to be_success
      expect((files - older).size).to eq(1)
      expect(calls).to include("INSERT").and end_with("rm --force --volumes vantageledger-backup-trial\n")
    end
  end

  it "stops at the first failure too if it is started through bash", :aggregate_failures do
    expect(run("bash", FAILS: "pg_dump")).not_to be_success
    expect(files).to eq(older)
  end

  it "leaves another run alone", :aggregate_failures do
    expect(run(LOCKED: "1")).not_to be_success
    expect(calls).to eq("")
  end
end
