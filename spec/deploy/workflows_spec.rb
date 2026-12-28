# frozen_string_literal: true

require "rails_helper"

# An action's code gets the token of its job. One that can write to the repository can push to master, which deploys.
RSpec.describe "The workflows" do
  let(:jobs) do
    Rails.root.glob(".github/workflows/*.yml").flat_map do |file|
      workflow = YAML.load_file(file)
      workflow["jobs"].map { |id, job| { "permissions" => workflow["permissions"], **job, "id" => id } }
    end
  end

  def powerful?(job) = job["permissions"].to_s.include?("write") || job["runs-on"].to_s.include?("self-hosted")

  it "run no action in a job that can write to the repository, nor on the server", :aggregate_failures do
    powerful = jobs.select { powerful?(it) }

    expect(powerful.pluck("id")).to contain_exactly("deploy", "merge_update", "sync")
    expect(powerful.flat_map { it["steps"].pluck("uses") }.compact).to be_empty
  end
end
