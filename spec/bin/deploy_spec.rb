# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "bin/deploy" do
  let(:dir) { Pathname(Dir.mktmpdir) }
  let(:commit) { Open3.capture2("git", "rev-parse", "HEAD", chdir: Rails.root.to_s).first.strip }

  before do
    { "docker" => 'echo "${GIT_COMMIT_SHA:-none}: $*" >> "$CALLS"', "curl" => "exit 0" }.each do |name, code|
      dir.join(name).write("#!/bin/bash\n#{code}\n")
      dir.join(name).chmod(0o755)
    end
  end

  after { dir.rmtree }

  def deploy
    env = { "PATH" => "#{dir}:#{ENV.fetch('PATH')}", "CALLS" => dir.join("calls").to_s, "GIT_COMMIT_SHA" => nil }
    Open3.capture2e(env, Rails.root.join("bin/deploy").to_s, "--no-pull").last
  end

  it "builds the image with the name of its commit, then migrates, then replaces the app", :aggregate_failures do
    expect(deploy).to be_success

    expect(dir.join("calls").readlines(chomp: true).first(3)).to eq(
      ["#{commit}: compose build app", "none: compose run --rm app bin/rails db:migrate db:setup_solid", "none: compose up -d"]
    )
  end
end
