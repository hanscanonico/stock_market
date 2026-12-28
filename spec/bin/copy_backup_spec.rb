# frozen_string_literal: true

require "rails_helper"
require "open3"

RSpec.describe "bin/copy_backup" do
  let(:dir) { Pathname(Dir.mktmpdir) }
  let(:dump) { dir.join("vantageledger_2026-12-28_0115.dump") }

  before do
    dump.write("all the rows")
    fake("docker")
  end

  after { dir.rmtree }

  # In place of the host's: notes its arguments, and what it is told on the side.
  def fake(command, code = "")
    dir.join(command).write(%(#!/bin/bash\necho "$*" >> "#{dir}/#{command}.calls"\n#{code}\n))
    dir.join(command).chmod(0o755)
  end

  def calls(command) = dir.join("#{command}.calls").then { it.exist? ? it.read : "" }

  def settings(bucket)
    dir.join("env").write(<<~ENV)
      POSTGRES_PASSWORD=other
      BACKUP_COPY_URL=#{bucket}   # the bucket's address
      BACKUP_COPY_KEY_ID="key-id"
      BACKUP_COPY_SECRET='key-secret'
    ENV
  end

  def run(bucket = nil)
    settings(bucket) if bucket
    env = { "PATH" => "#{dir}:#{ENV.fetch('PATH')}", "ENV_FILE" => dir.join("env").to_s }
    Open3.capture2e(env, Rails.root.join("bin/copy_backup").to_s, dump.to_s)
  end

  it "puts the file in the bucket under the day's name, signed and with its checksum, then notes it", :aggregate_failures do
    answering_one_request(200) do |url, request|
      expect(run("#{url}/copies/").last).to be_success

      expect(request[:line]).to match(%r{\APUT /copies/vantageledger_(Mon|Tue|Wed|Thu|Fri|Sat|Sun)\.dump })
      expect(request[:body]).to eq("all the rows")
      expect(request[:headers]["authorization"]).to match(%r{\AAWS4-HMAC-SHA256 Credential=key-id/\d{8}/auto/s3/aws4_request, })
      expect(request[:headers]["content-md5"]).to eq(Digest::MD5.base64digest("all the rows"))
    end
    expect(calls("docker")).to match(/UPDATE database_backups SET copied_at = now\(\) .* WHERE name = '#{dump.basename}'$/)
  end

  it "fails if the bucket refuses the file, says why and notes nothing", :aggregate_failures do
    answering_one_request(403, body: "<Code>SignatureDoesNotMatch</Code>") do |url|
      output, status = run("#{url}/copies")

      expect(status).not_to be_success
      expect(output).to include("SignatureDoesNotMatch")
    end
    expect(calls("docker")).to eq("")
  end

  it "keeps the key out of the list of running commands", :aggregate_failures do
    fake("curl", %(cat > "#{dir}/told"))
    run("https://bucket.invalid/copies")

    expect(dir.join("told").read).to eq(%(user = "key-id:key-secret"\n))
    expect(calls("curl")).to include("https://bucket.invalid/copies/vantageledger_")
    expect(calls("curl")).not_to include("key-secret")
  end

  it "does nothing without a bucket, or without its line, or without settings", :aggregate_failures do
    fake("curl")

    expect(run.last).to be_success
    dir.join("env").write("POSTGRES_PASSWORD=other\n")
    expect(run.last).to be_success
    expect(run("").last).to be_success
    expect(calls("curl") + calls("docker")).to eq("")
  end
end
