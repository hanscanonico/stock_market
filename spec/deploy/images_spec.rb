# frozen_string_literal: true

require "rails_helper"

# The server downloads a tag once. Dependabot raises an exact version, but not "latest" or "17".
RSpec.describe "The images of docker-compose.yml" do
  let(:services) { YAML.load_file(Rails.root.join("docker-compose.yml"), aliases: true).fetch("services") }

  it "are exact versions, and the Debian release that sorted the indexes" do
    expect(services.transform_values { it["image"] }.compact).to match(
      "db" => /\Apostgres:17\.\d+-trixie\z/, "cloudflared" => /:\d+\.\d+\.\d+\z/
    )
  end
end
