# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "bin/merge_update" do
  let(:dir) { Pathname(Dir.mktmpdir) }
  let(:grouped) { update(title: "Bump the minor-and-patch group with 2 updates", body: body) }
  let(:body) do
    <<~MARKDOWN
      Bumps the minor-and-patch group with 2 updates: [pagy](https://github.com/ddnexus/pagy) and [debug](https://github.com/ruby/debug).

      Updates `pagy` from 43.8.11 to 43.8.12
      - [Commits](https://github.com/ddnexus/pagy/compare/43.8.11...43.8.12)

      Updates `debug` from 1.13.2 to 1.13.3
    MARKDOWN
  end

  # Plays GitHub: answers with the open pull requests of the branch, notes what else is asked, and refuses a merge that
  # many times.
  before do
    dir.join("gh").write(<<~BASH)
      #!/bin/bash
      if [ "$*" = "api -X GET repos/someone/app/pulls -f head=someone:dependabot/npm" ]; then
        echo "$FOUND"
        exit "$LOOKUP"
      fi
      printf '%s|' "$@" >> "$CALLS"
      echo >> "$CALLS"
      [ "$1 $2" != "pr merge" ] || [ "$(grep -c '^pr|merge' "$CALLS")" -gt "$REFUSALS" ]
    BASH
    dir.join("sleep").write("#!/bin/bash\n")
    dir.glob("*").each { it.chmod(0o755) }
  end

  after { dir.rmtree }

  def update(title:, body: "Bumps [stripe](https://github.com/stripe/stripe-ruby) from 21.1.0 to 21.2.0.",
             author: "dependabot[bot]", commit: "abc123")
    { number: 7, title: title, body: body, user: { login: author }, head: { sha: commit } }
  end

  def run(*found, refusals: 0, lookup: 0)
    env = { "PATH" => "#{dir}:#{ENV.fetch('PATH')}", "CALLS" => dir.join("calls").to_s, "GH_REPO" => "someone/app",
            "FOUND" => found.to_json, "LOOKUP" => lookup.to_s, "REFUSALS" => refusals.to_s }
    Open3.capture2e(env, Rails.root.join("bin/merge_update").to_s, "dependabot/npm", "abc123").last
  end

  def calls_for(...)
    run(...)
    dir.join("calls").then { it.exist? ? it.read : "" }
  end

  it "merges the commit that was tested, with a message of our own, then has master tested and deployed" do
    expect(calls_for(grouped)).to eq(<<~CALLS)
      pr|merge|7|--squash|--match-head-commit|abc123|--subject|Bump the minor-and-patch group with 2 updates (#7)|--body|Updates `pagy` from 43.8.11 to 43.8.12
      Updates `debug` from 1.13.2 to 1.13.3|
      workflow|run|ci.yml|--ref|master|
    CALLS
  end

  it "merges a minor update that comes alone" do
    expect(calls_for(update(title: "Bump stripe from 21.1.0 to 21.2.0"))).to include("pr|merge|7|", "workflow|run|")
  end

  it "merges a version that starts with the year, also into a new year" do
    expect(calls_for(update(title: "Bump cloudflare/cloudflared from 2026.12.2 to 2027.1.0"))).to include("pr|merge|7|")
  end

  it "leaves a major update for a person" do
    expect(calls_for(update(title: "Bump stripe from 21.1.0 to 22.0.0"))).to be_empty
  end

  it "leaves a title without a version for a person" do
    expect(calls_for(update(title: "Bump the frontend group with 3 updates"))).to be_empty
  end

  it "does nothing on a branch without a pull request of Dependabot's", :aggregate_failures do
    expect(calls_for).to be_empty
    expect(calls_for(update(title: "Bump stripe from 21.1.0 to 21.2.0", author: "someone"))).to be_empty
  end

  it "does nothing once the branch has another commit than the one tested" do
    expect(calls_for(update(title: "Bump stripe from 21.1.0 to 21.2.0", commit: "def456"))).to be_empty
  end

  it "fails, rather than find nothing, while GitHub can't be asked" do
    expect(run(lookup: 1)).not_to be_success
  end

  it "tries again once, since GitHub refuses a merge during another one" do
    expect(calls_for(grouped, refusals: 1)).to match(/^pr\|merge.*^pr\|merge.*^workflow/m)
  end

  it "fails and has nothing deployed after a second refusal", :aggregate_failures do
    expect(run(grouped, refusals: 2)).not_to be_success
    expect(dir.join("calls").read).not_to include("workflow")
  end
end
