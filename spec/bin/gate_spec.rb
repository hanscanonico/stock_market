# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "bin/gate" do
  let(:repository) { Pathname(Dir.mktmpdir) }
  let(:times) { repository.join(".git/gate.times") }
  # Run from a commit hook, this spec would otherwise lock and write in the real repository.
  let(:env) do
    { "PATH" => "#{repository.join('tools')}:#{ENV.fetch('PATH')}", "TEST_ENV_NUMBER" => "9", "CLOCK_AT" => nil,
      "GIT_DIR" => nil, "GIT_INDEX_FILE" => nil, "GIT_WORK_TREE" => nil }
  end

  # Its rspec records 1.5 seconds for each file, and prints FAILS as its failed examples. It can't load UNREADABLE.
  let(:bundle) do
    <<~BASH
      [[ "$2" == ruby ]] && { shift; exec "$@"; }
      [[ "$2" == rspec ]] || exit 0
      [[ -n "$UNREADABLE" && "$*" == *"$UNREADABLE"* ]] && exit 1
      for word in "$@"; do
        [[ "$before" == "--out" ]] && out=$word
        before=$word
      done
      for file in "$@"; do [[ "$file" == spec/* ]] && echo "$file:1.5" >> "$out"; done
      echo "2 examples, 0 failures"
      [[ -z "$FAILS" ]] || { echo "$FAILS"; exit 1; }
    BASH
  end

  before do
    tool("tools/bundle", bundle)
    tool("tools/sleep", "exec /bin/sleep 0.1")
    %w[tools/actionlint bin/rails bin/rubocop bin/erb_lint bin/comment_lint bin/brakeman bin/importmap].each { tool(it, "exit 0") }
    repository.join("bin/vendor_js").write("")
    FileUtils.cp(Rails.root.join("bin/gate"), repository.join("bin/gate"))
    Open3.capture2e(env, "git", "init", "-q", chdir: repository.to_s)
  end

  after { repository.rmtree }

  def tool(name, code)
    repository.join(name).tap { it.dirname.mkpath }.write("#!/bin/bash\n#{code}\n")
    repository.join(name).chmod(0o755)
  end

  def specs(*names)
    names.each { |name| repository.join(name).tap { it.dirname.mkpath }.write("# A spec") }
  end

  def gate(**changes) = Open3.capture2e(env.merge(changes.transform_keys(&:to_s)), repository.join("bin/gate").to_s)

  it "gives each part as much to do, by the times of the last run", :aggregate_failures do
    seconds = { "spec/a_spec.rb" => 0.9, "spec/b_spec.rb" => 0.5, "spec/system/c_spec.rb" => 0.6, "spec/system/d_spec.rb" => 0.4,
                "spec/system/e_spec.rb" => 0.3 }
    specs(*seconds.keys)
    times.write(seconds.map { |file, time| "#{file}:#{time}\n" }.join)

    expect(gate.last).to be_success
    parts = Array.new(3) { |i| repository.join("tmp/gate/part#{i + 1}.txt").readlines(chomp: true) }
    expect(parts.map { |files| files.sum { seconds.fetch(it) } }).to all(be_within(0.001).of(0.9))
  end

  it "keeps the times of its specs for the next run", :aggregate_failures do
    specs("spec/a_spec.rb", "spec/b_spec.rb", "spec/system/c_spec.rb", "spec/system/d_spec.rb")

    expect(gate.last).to be_success
    expect(times.readlines(chomp: true)).to contain_exactly("spec/a_spec.rb:1.5", "spec/b_spec.rb:1.5", "spec/system/c_spec.rb:1.5",
                                                            "spec/system/d_spec.rb:1.5")
  end

  it "holds on to the times of the last run that could load every file", :aggregate_failures do
    specs("spec/a_spec.rb", "spec/b_spec.rb", "spec/c_spec.rb")
    times.write("spec/a_spec.rb:0.9\n")

    expect(gate("UNREADABLE" => "spec/b_spec.rb").last).not_to be_success
    expect(times.read).to eq("spec/a_spec.rb:0.9\n")
  end

  it "runs no spec if the files can't be shared out", :aggregate_failures do
    specs("spec/a_spec.rb", "spec/b_spec.rb", "spec/c_spec.rb")
    said, status = gate("RUBYOPT" => "-rmissing")

    expect(status).not_to be_success
    expect(said).not_to include("rspec1")
  end

  it "names the examples that failed, those written in a loop too", :aggregate_failures do
    specs("spec/a_spec.rb", "spec/b_spec.rb", "spec/c_spec.rb")
    failed = ["rspec ./spec/a_spec.rb:12 # A price rises", "rspec './spec/a_spec.rb[1:5]' # A price falls"]
    said, status = gate("FAILS" => failed.join("\n"))

    expect(status).not_to be_success
    expect(said.lines(chomp: true)).to include("FAILED rspec1 2 examples, 0 failures", *failed)
  end

  it "waits while another worktree's gate runs", :aggregate_failures do
    specs("spec/a_spec.rb", "spec/b_spec.rb", "spec/c_spec.rb")
    repository.join(".git/gate.lock.holder").write("/worktrees/other, started at 12:00\n")
    lock = repository.join(".git/gate.lock").open("a")
    lock.flock(File::LOCK_EX)

    Open3.popen2e(env, repository.join("bin/gate").to_s) do |_, said, run|
      Timeout.timeout(60) do
        expect(said.gets).to eq("Waiting for the gate of /worktrees/other, started at 12:00\n")
        lock.close
        expect(said.gets).to match(/, started at \d\d:\d\d$/)
        expect(run.value).to be_success
      end
    ensure
      Process.kill(:TERM, run.pid) if run.alive?
    end
  end
end
