# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "bin/deploy" do
  let(:dir) { Pathname(Dir.mktmpdir) }
  let(:commit) { Open3.capture2("git", "rev-parse", "HEAD", chdir: Rails.root.to_s).first.strip }

  let(:docker) do
    <<~BASH
      case "$*" in
        "compose config --images db") echo "postgres:17.12" ;;
        "compose ps --format {{.Image}} db") echo "$DATABASE" ;;
        *) echo "${GIT_COMMIT_SHA:-none}: $*" >> "$CALLS"; [[ $* != "$BROKEN"* ]] ;;
      esac
    BASH
  end

  before do
    { "docker" => docker, "curl" => '[[ $* != *"$SILENT"* ]]', "sleep" => "exit 0" }.each do |name, code|
      dir.join(name).write("#!/bin/bash\n#{code}\n")
      dir.join(name).chmod(0o755)
    end
  end

  after { dir.rmtree }

  def deploy(silent: "no address", database: "postgres:17.12", broken: "no command")
    env = { "PATH" => "#{dir}:#{ENV.fetch('PATH')}", "CALLS" => dir.join("calls").to_s, "GIT_COMMIT_SHA" => nil,
            "SILENT" => silent, "DATABASE" => database, "BROKEN" => broken }
    Open3.capture2e(env, Rails.root.join("bin/deploy").to_s, "--no-pull")
  end

  it "builds the image with the name of its commit, then migrates, then replaces the app", :aggregate_failures do
    expect(deploy.last).to be_success

    expect(dir.join("calls").readlines(chomp: true).first(3)).to eq(
      ["#{commit}: compose build app", "none: compose run --rm app bin/rails db:migrate db:setup_solid", "none: compose up -d"]
    )
  end

  it "stops the app before the database is replaced, once the new one is there" do
    deploy(database: "postgres:17.11")

    expect(dir.join("calls").readlines(chomp: true)[1..3]).to eq(
      ["none: compose pull db", "none: compose stop app", "none: compose run --rm app bin/rails db:migrate db:setup_solid"]
    )
  end

  it "leaves the app running as it was if the migration fails", :aggregate_failures do
    expect(deploy(database: "postgres:17.11", broken: "compose run").last).not_to be_success

    expect(dir.join("calls").readlines(chomp: true).last).to eq("none: compose start app")
  end

  { "http://127.0.0.1:8080/up" => "app", "https://vantage-ledger.com/up" => "cloudflared" }.each do |address, service|
    it "fails while #{address} doesn't answer, and says where to look", :aggregate_failures do
      output, result = deploy(silent: address)

      expect(result).not_to be_success
      expect(output).to include("No answer from #{address}", "docker compose logs #{service}")
      expect(output).not_to include("Deployed")
    end
  end
end
