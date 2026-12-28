# frozen_string_literal: true

require "rails_helper"

# The server downloads a tag once. Dependabot raises an exact version, but not "latest" or "17".
RSpec.describe "The images of docker-compose.yml" do
  let(:services) { YAML.load_file(Rails.root.join("docker-compose.yml"), aliases: true).fetch("services") }

  it "are exact versions" do
    expect(services.values.filter_map { it["image"] }).to all(match(/:\d+\.\d+(\.\d+)?(-[a-z]+)?\z/)).and be_present
  end
end
