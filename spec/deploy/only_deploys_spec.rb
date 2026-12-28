# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "deploy/runner/only_deploys.sh" do
  let(:deploy) do
    { "GITHUB_REPOSITORY" => "hanscanonico/stock_market", "GITHUB_EVENT_NAME" => "push", "GITHUB_REF" => "refs/heads/master" }
  end

  # Plays the runner's worker, which goes on to the steps marked always() whatever the check says.
  def worker(env)
    guard = Rails.root.join("deploy/runner/only_deploys.sh")
    Open3.capture2e(env, "bash", "-c", "bash -e #{guard}; echo the check says $?, next step")
  end

  %w[push workflow_dispatch].each do |event|
    it "lets a #{event} on master deploy" do
      output, = worker(deploy.merge("GITHUB_EVENT_NAME" => event))

      expect(output).to eq("the check says 0, next step\n")
    end
  end

  { "a pull request" => { "GITHUB_EVENT_NAME" => "pull_request", "GITHUB_REF" => "refs/pull/1/merge" },
    "a pull request that names master" => { "GITHUB_EVENT_NAME" => "pull_request_target" },
    "a push to another branch" => { "GITHUB_REF" => "refs/heads/master-2" },
    "a run asked for on another branch" => { "GITHUB_EVENT_NAME" => "workflow_dispatch", "GITHUB_REF" => "refs/heads/x" },
    "another repository" => { "GITHUB_REPOSITORY" => "someone/stock_market" },
    "a job that says nothing" => { "GITHUB_REPOSITORY" => nil, "GITHUB_EVENT_NAME" => nil, "GITHUB_REF" => nil } }.each do |job, changes|
    it "ends the worker of #{job} before its next step", :aggregate_failures do
      output, status = worker(deploy.merge(changes))

      expect(output).to eq("This runner only deploys master.\n")
      expect(status.termsig).to eq(Signal.list["KILL"])
    end
  end
end
